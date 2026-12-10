import { spawn } from 'child_process';
import * as fs from 'fs';
import * as path from 'path';
import * as vscode from 'vscode';
import { NoCompilerMessage } from './compilerLocator';
import { log } from './logger';
import { SessionCompiler, SessionCompilerSource } from './sessionCompiler';
import { appendRunOutput, childList, pipeLines } from './testItems';
import {
	fileStamp,
	isIgnoredDirectory,
	isTestFileName,
	isUnchangedSince,
	parseTestDeclarations,
	parseTestRunDocument,
	pathKey,
	resultKey,
	testBuildDirectory,
	TestFileGlob,
	testFilterFor,
	testKey,
	TestProjectExitCode,
	testRunTarget,
	TestRunDocument,
	TestVerdict,
	verdictFor
} from './unitTestModel';
import { untrustedRefusal } from './workspaceTrust';

const IGNORE_MARKER_GLOB = '**/.maxonignore';
const COMMAND_ECHO_PREFIX = '> ';
const JSON_FLAG = '--json';
const FILTER_FLAG = '--filter=';
const DISCOVERY_CHUNK_FILES = 200;

interface DiscoveryScan {
	ignoredDirectories: Map<string, boolean>;
	rereadAll: boolean;
}

interface QueuedDiscovery {
	rereadAll: boolean;
	done: Promise<void>;
}

interface DeclaredTestItem {
	file: string;
	name: string;
}

export interface UnitTestController {
	controller: vscode.TestController;
	runProfile: vscode.TestRunProfile;
}

/**
 * The Test Explorer: every `test` declaration in the workspace's `.maxtest` files, run by the compiler
 * `maxon/compiler` names.
 *
 * `sessionCompiler` is asked at run time, because the language server starts after activation registers this.
 */
export function registerUnitTestController(sessionCompiler: SessionCompilerSource): UnitTestController & { registration: vscode.Disposable; } {
	const controller = vscode.tests.createTestController('maxonTests', 'Maxon Tests');
	const fileItems = new Map<string, vscode.TestItem>();
	const declared = new Map<string, DeclaredTestItem>();
	const stamps = new Map<string, string>();

	function syncFile(uri: vscode.Uri, scan?: DiscoveryScan): void {
		const file = uri.fsPath;
		const folder = vscode.workspace.getWorkspaceFolder(uri);

		// `maxon test` never compiles a file beneath a `.maxonignore`, so it has no tests to show.
		if (!folder || !isTestFileName(file) || isIgnoredDirectory(path.dirname(file), scan?.ignoredDirectories)) {
			removeFile(uri);
			return;
		}

		const key = pathKey(file);
		let content: string;
		let version: fs.Stats;
		try {
			version = fs.statSync(file);

			// A rescan must not re-read every test file. Only a watcher event or an explicit refresh
			// (`rereadAll`) forces a re-read.
			if (scan && !scan.rereadAll && fileItems.has(key) && isUnchangedSince(stamps.get(key), version)) return;

			content = fs.readFileSync(file, 'utf8');
		} catch (err) {
			log(`Could not read ${file}: ${err}`);
			removeFile(uri);
			return;
		}

		let fileItem = fileItems.get(key);
		if (!fileItem) {
			fileItem = controller.createTestItem(uri.toString(), vscode.workspace.asRelativePath(uri, true), uri);
			controller.items.add(fileItem);
			fileItems.set(key, fileItem);
		}

		const children: vscode.TestItem[] = [];
		for (const test of parseTestDeclarations(content)) {
			const id = testKey(file, test.name);
			const item = fileItem.children.get(id) ?? controller.createTestItem(id, test.name, uri);
			const position = new vscode.Position(test.line, test.column);
			item.range = new vscode.Range(position, position);
			declared.set(id, { file, name: test.name });
			children.push(item);
		}

		const kept = new Set(children.map(child => child.id));
		for (const stale of childList(fileItem)) {
			if (!kept.has(stale.id)) declared.delete(stale.id);
		}
		fileItem.children.replace(children);

		// Recorded only after the children are replaced, so a parse that throws is retried by the next
		// scan.
		stamps.set(key, fileStamp(version));
	}

	function removeFile(uri: vscode.Uri): void {
		const key = pathKey(uri.fsPath);
		const fileItem = fileItems.get(key);
		if (!fileItem) return;

		for (const child of childList(fileItem)) declared.delete(child.id);
		controller.items.delete(fileItem.id);
		fileItems.delete(key);
		stamps.delete(key);
	}

	async function scanWorkspace(rereadAll: boolean): Promise<void> {
		const uris = await vscode.workspace.findFiles(TestFileGlob);
		const found = new Set(uris.map(uri => pathKey(uri.fsPath)));

		for (const [key, item] of [...fileItems]) {
			if (!found.has(key) && item.uri) removeFile(item.uri);
		}

		const scan: DiscoveryScan = { ignoredDirectories: new Map<string, boolean>(), rereadAll };
		// Yielding between chunks keeps a cold scan of a large workspace from freezing the extension
		// host.
		for (let first = 0; first < uris.length; first += DISCOVERY_CHUNK_FILES) {
			for (const uri of uris.slice(first, first + DISCOVERY_CHUNK_FILES)) syncFile(uri, scan);

			await new Promise<void>(resolve => setImmediate(resolve));
		}

		log(`Discovered ${declared.size} test(s) across ${fileItems.size} test file(s)`);
	}

	// Scans run one after another and at most one waits. A request joining the waiting scan keeps
	// `rereadAll` if either caller asked for it, so a refresh storm costs one forced scan, and a
	// refresh resolves only after a complete scan that started once it was asked.
	let lastScan: Promise<void> = Promise.resolve();
	let queuedScan: QueuedDiscovery | undefined;

	function discoverAll(rereadAll: boolean): Promise<void> {
		if (queuedScan) {
			queuedScan.rereadAll = queuedScan.rereadAll || rereadAll;
			return queuedScan.done;
		}

		const queued: QueuedDiscovery = { rereadAll, done: Promise.resolve() };
		queued.done = lastScan.then(() => {
			queuedScan = undefined;
			return scanWorkspace(queued.rereadAll);
		});
		queuedScan = queued;
		lastScan = queued.done.catch(() => undefined);

		return queued.done;
	}

	controller.refreshHandler = () => discoverAll(true);
	discoverAll(false).catch(err => log(`Test discovery failed: ${err}`));

	const testFileWatcher = vscode.workspace.createFileSystemWatcher(TestFileGlob);
	testFileWatcher.onDidCreate(uri => syncFile(uri));
	testFileWatcher.onDidChange(uri => syncFile(uri));
	testFileWatcher.onDidDelete(removeFile);

	// A marker added or removed changes which test files any compile can see.
	const ignoreMarkerWatcher = vscode.workspace.createFileSystemWatcher(IGNORE_MARKER_GLOB, false, true, false);
	const rediscover = () => { discoverAll(false).catch(err => log(`Test discovery failed: ${err}`)); };
	ignoreMarkerWatcher.onDidCreate(rediscover);
	ignoreMarkerWatcher.onDidDelete(rediscover);

	const projectCommands = new Map<string, Promise<void>>();
	const runProfile = controller.createRunProfile('Run', vscode.TestRunProfileKind.Run, (request, token) => startTestRun(request, token), true);

	// Every `maxon test` aimed at one directory, a project or the files run alone in it, writes the same
	// `.maxon/test/` tree, so two such commands run one after the other.
	function exclusivelyInBuildDirectory<T>(testTarget: string, work: () => Promise<T>): Promise<T> {
		const key = pathKey(testBuildDirectory(testTarget));
		const previous = projectCommands.get(key) ?? Promise.resolve();
		const result = previous.then(work);
		const settled = result.then(() => undefined, () => undefined);

		projectCommands.set(key, settled);
		void settled.then(() => {
			if (projectCommands.get(key) === settled) projectCommands.delete(key);
		});

		return result;
	}

	async function startTestRun(request: vscode.TestRunRequest, token: vscode.CancellationToken): Promise<void> {
		const run = controller.createTestRun(request);

		try {
			const requested = requestedTests(request);
			if (requested.length === 0) return;

			const refusal = untrustedRefusal(vscode.workspace.isTrusted);
			if (refusal) {
				erroredAll(run, requested, refusal);
				return;
			}

			let session: SessionCompiler | undefined;
			try {
				session = await sessionCompiler();
			} catch (err) {
				erroredAll(run, requested, `Could not learn which compiler runs the tests: ${err instanceof Error ? err.message : err}`);
				return;
			}

			if (!session) {
				erroredAll(run, requested, NoCompilerMessage);
				return;
			}

			for (const item of requested) run.enqueued(item);

			for (const project of groupByProject(requested)) {
				if (token.isCancellationRequested) break;
				await runProject(session.path, project, run, token);
			}
		} catch (err) {
			log(`Test run failed: ${err}`);
			run.appendOutput(`Test run failed: ${err}\r\n`);
		} finally {
			run.end();
		}
	}

	function requestedTests(request: vscode.TestRunRequest): vscode.TestItem[] {
		const excluded = new Set((request.exclude ?? []).map(item => item.id));
		const seeds: vscode.TestItem[] = [];
		if (request.include) {
			seeds.push(...request.include);
		} else {
			controller.items.forEach(item => seeds.push(item));
		}

		const out = new Map<string, vscode.TestItem>();
		for (const seed of seeds) {
			if (excluded.has(seed.id)) continue;

			if (declared.has(seed.id)) {
				out.set(seed.id, seed);
				continue;
			}

			for (const child of childList(seed)) {
				if (!excluded.has(child.id)) out.set(child.id, child);
			}
		}
		return [...out.values()];
	}

	interface TestProject {
		testTarget: string;
		workingDirectory: string;
	}

	interface ProjectRun extends TestProject {
		tests: vscode.TestItem[];
		filter: string | undefined;
	}

	function projectOf(file: string): TestProject {
		const folder = vscode.workspace.getWorkspaceFolder(vscode.Uri.file(file));
		if (!folder) throw new Error(`${file} is in no workspace folder`);

		return {
			testTarget: testRunTarget(file, folder.uri.fsPath),
			workingDirectory: folder.uri.fsPath
		};
	}

	function groupByProject(requested: vscode.TestItem[]): ProjectRun[] {
		const located = new Map<string, TestProject>();
		const locate = (file: string) => {
			const key = pathKey(file);
			let project = located.get(key);
			if (!project) {
				project = projectOf(file);
				located.set(key, project);
			}
			return project;
		};

		const requestedIds = new Set(requested.map(item => item.id));
		const groups = new Map<string, ProjectRun & { wholeProject: boolean; }>();

		for (const item of requested) {
			const test = declaredTest(item);
			const located = locate(test.file);
			const key = pathKey(located.testTarget);
			let group = groups.get(key);
			if (!group) {
				group = { ...located, tests: [], filter: undefined, wholeProject: true };
				groups.set(key, group);
			}
			group.tests.push(item);
		}

		// A project runs unfiltered only when every test discovered in it is requested.
		for (const [id, test] of declared) {
			if (requestedIds.has(id)) continue;
			const group = groups.get(pathKey(locate(test.file).testTarget));
			if (group) group.wholeProject = false;
		}

		return [...groups.values()].map(group => {
			const wholeFiles: string[] = [];
			const testNames: string[] = [];

			for (const fileItem of fileItems.values()) {
				const tests = childList(fileItem).filter(child => requestedIds.has(child.id));
				if (tests.length === 0 || !group.tests.includes(tests[0])) continue;

				if (tests.length === fileItem.children.size) {
					wholeFiles.push(declaredTest(tests[0]).file);
				} else {
					testNames.push(...tests.map(child => declaredTest(child).name));
				}
			}

			return {
				testTarget: group.testTarget,
				workingDirectory: group.workingDirectory,
				tests: group.tests,
				filter: testFilterFor({ wholeFiles, testNames }, group.workingDirectory, group.wholeProject)
			};
		});
	}

	function declaredTest(item: vscode.TestItem): DeclaredTestItem {
		const test = declared.get(item.id);
		if (!test) throw new Error(`The test item '${item.label}' is not a discovered test`);
		return test;
	}

	function testCommandArguments(project: ProjectRun, modeFlags: string[]): string[] {
		const args = ['test', project.testTarget, ...modeFlags, JSON_FLAG];
		if (project.filter !== undefined) args.push(`${FILTER_FLAG}${project.filter}`);
		return args;
	}

	async function runTestCommand(compiler: string, args: string[], project: ProjectRun, run: vscode.TestRun, token: vscode.CancellationToken): Promise<CompilerExit | undefined> {
		log(`Running ${compiler} ${args.join(' ')} in ${project.workingDirectory}`);
		run.appendOutput(`${COMMAND_ECHO_PREFIX}${compiler} ${args.join(' ')}\r\n`);

		const outcome = await runCompiler(compiler, args, project.workingDirectory, run, token);
		switch (outcome.kind) {
			case 'exited':
				return outcome;
			case 'cancelled':
				return undefined;
			case 'failedToStart':
				erroredAll(run, project.tests, `Could not run ${compiler}: ${outcome.error}`);
				return undefined;
			default:
				throw new Error(`runTestCommand: unhandled compiler outcome ${JSON.stringify(outcome)}`);
		}
	}

	async function runProject(compiler: string, project: ProjectRun, run: vscode.TestRun, token: vscode.CancellationToken): Promise<void> {
		for (const item of project.tests) run.started(item);

		const outcome = await exclusivelyInBuildDirectory(project.testTarget, () => runTestCommand(compiler, testCommandArguments(project, []), project, run, token));
		if (!outcome) return;

		if (outcome.code !== TestProjectExitCode.AllPassed && outcome.code !== TestProjectExitCode.TestsFailed) {
			erroredAll(run, project.tests, `maxon test could not run the tests (exit code ${outcome.code})${compilerSaid(outcome)}`);
			return;
		}

		let document: TestRunDocument;
		try {
			document = parseTestRunDocument(outcome.stdout);
		} catch (err) {
			erroredAll(run, project.tests, `maxon test exited with code ${outcome.code} without a report this extension could read: ${err}\n${outcome.stdout.trim()}`);
			return;
		}

		reportResults(document, project, run);
	}

	function reportResults(document: TestRunDocument, project: ProjectRun, run: vscode.TestRun): void {
		const byKey = new Map(project.tests.map(item => {
			const test = declaredTest(item);
			return [testKey(test.file, test.name), item] as const;
		}));
		const reported = new Set<vscode.TestItem>();

		for (const result of document.results) {
			const item = byKey.get(resultKey(result, project.workingDirectory));
			if (!item) continue;

			reported.add(item);
			const test = declaredTest(item);

			if (result.output) {
				run.appendOutput(result.output.replace(/\r?\n/g, '\r\n') + '\r\n', itemLocation(item), item);
			}
			applyVerdict(run, item, verdictFor(result, test.file, project.workingDirectory));
		}

		for (const item of project.tests) {
			if (reported.has(item)) continue;

			if (document.reason) {
				run.errored(item, new vscode.TestMessage(`maxon test ran nothing: ${document.reason}`));
			} else {
				run.errored(item, new vscode.TestMessage('maxon test reported no result for this test. It compiles the files as saved on disk, so a test that is unsaved or was renamed is not among its results.'));
			}
		}
	}

	const disposables = [controller, testFileWatcher, ignoreMarkerWatcher];
	return { controller, runProfile, registration: new vscode.Disposable(() => disposables.forEach(d => d.dispose())) };
}

function itemLocation(item: vscode.TestItem): vscode.Location | undefined {
	return item.uri && item.range ? new vscode.Location(item.uri, item.range) : undefined;
}

function applyVerdict(run: vscode.TestRun, item: vscode.TestItem, verdict: TestVerdict): void {
	if (verdict.kind === 'passed') {
		run.passed(item, verdict.durationMs);
		return;
	}

	const message = new vscode.TestMessage(verdict.message);
	message.location = verdict.location
		? new vscode.Location(vscode.Uri.file(verdict.location.file), new vscode.Position(verdict.location.line, 0))
		: itemLocation(item);

	if (verdict.kind === 'failed') {
		run.failed(item, message, verdict.durationMs);
	} else {
		run.errored(item, message, verdict.durationMs);
	}
}

function erroredAll(run: vscode.TestRun, items: vscode.TestItem[], text: string): void {
	const message = new vscode.TestMessage(text);
	for (const item of items) run.errored(item, message);
}

type CompilerOutcome =
	| { kind: 'exited'; code: number | null; stdout: string; stderr: string; }
	| { kind: 'failedToStart'; error: string; }
	| { kind: 'cancelled'; };

type CompilerExit = Extract<CompilerOutcome, { kind: 'exited'; }>;

function compilerSaid(outcome: { stdout: string; stderr: string; }): string {
	const said = outcome.stderr.trim() || outcome.stdout.trim();
	return said ? `:\n${said}` : '.';
}

function runCompiler(
	compiler: string,
	args: string[],
	cwd: string,
	run: vscode.TestRun,
	token: vscode.CancellationToken
): Promise<CompilerOutcome> {
	if (token.isCancellationRequested) return Promise.resolve({ kind: 'cancelled' });

	return new Promise(resolve => {
		const child = spawn(compiler, args, { cwd });
		let stdout = '';
		let stderr = '';
		let settled = false;
		const settle = (outcome: CompilerOutcome) => {
			if (settled) return;
			settled = true;
			cancellation.dispose();
			resolve(outcome);
		};

		const cancellation = token.onCancellationRequested(() => child.kill());

		child.stdout.setEncoding('utf8');
		child.stdout.on('data', (chunk: string) => { stdout += chunk; });
		pipeLines(child.stderr, line => {
			stderr += line + '\n';
			appendRunOutput(run, line);
		});

		child.on('error', err => settle({ kind: 'failedToStart', error: err.message }));
		child.on('close', code => settle(token.isCancellationRequested ? { kind: 'cancelled' } : { kind: 'exited', code, stdout, stderr }));
	});
}
