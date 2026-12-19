import * as vscode from 'vscode';
import { NoCompilerMessage } from './compilerLocator';
import { debugTestToVerdict } from './debugAdapter';
import { log } from './logger';
import { SessionCompiler, SessionCompilerSource } from './sessionCompiler';
import { CompilerExit, compilerSaid, ListingDeadlineMs, runCompiler } from './compilerProcess';
import { appendRunOutput, childList, runDeadlineMs } from './testItems';
import {
	ListedRoot,
	listsWholeRoot,
	parseTestListDocument,
	parseTestRunDocument,
	pathKey,
	printedDocument,
	reportedPath,
	resultKey,
	testFilterFor,
	testKey,
	TestRunDocument,
	TestVerdict,
	undocumentedExit,
	verdictFor
} from './unitTestModel';
import { untrustedRefusal } from './workspaceTrust';

const TestFileGlob = '**/*.maxtest';
const IgnoreMarkerGlob = '**/.maxonignore';
const ProjectFileGlob = '**/*.maxproj';
const CommandEchoPrefix = '> ';
const TestCommand = 'test';
const ListFlag = '--list';
const JsonFlag = '--json';
const FilterFlag = '--filter=';
// Saving a file, or a run staging its sources, raises several events at once; they are listed together.
const ChangeSettleMs = 300;

interface DeclaredTest {
	file: string;
	name: string;
	/** One-based: the line of the declaration. */
	line: number;
	/** The root `maxon test` compiles the test from, as the listing reported it. */
	root: string;
	/** The `--select=` token `maxon test --list --json` reported. */
	select: string;
}

/** What the last listing of one workspace folder reported, or why it reported nothing. */
type FolderListing = { kind: 'listed'; roots: ListedRoot[]; } | { kind: 'refused'; problem: string; };

interface ShownRoot {
	root: string;
	/** A listing named every test of the root, so a run of all of them needs no filter. */
	whole: boolean;
	item: vscode.TestItem;
}

export interface UnitTestController {
	controller: vscode.TestController;
	runProfile: vscode.TestRunProfile;
	debugProfile: vscode.TestRunProfile;
	/** Lists every workspace folder again, through the compiler the session names. */
	discover(): Promise<void>;
}

/**
 * The Test Explorer: one node for each root that `maxon test <folder> --list --json` of the compiler
 * `maxon/compiler` names reports for a workspace folder, its files of tests beneath it, each run from
 * that root.
 *
 * `sessionCompiler` is asked at each use, because the language server starts after activation registers this,
 * and the extension calls `discover` once it has.
 */
export function registerUnitTestController(sessionCompiler: SessionCompilerSource): UnitTestController & { registration: vscode.Disposable; } {
	const controller = vscode.tests.createTestController('maxonTests', 'Maxon Tests');
	const listings = new Map<string, { folder: string; listing: FolderListing; }>();
	const shownRoots = new Map<string, ShownRoot>();
	const declared = new Map<string, DeclaredTest>();

	async function listFolder(compiler: string, folder: string): Promise<FolderListing> {
		const outcome = await runCompiler({ compiler, args: [TestCommand, folder, ListFlag, JsonFlag], cwd: folder, deadlineMs: ListingDeadlineMs });
		if (outcome.kind === 'failedToStart') return { kind: 'refused', problem: `Could not run ${compiler}: ${outcome.error}` };
		if (outcome.kind === 'cancelled') throw new Error('listFolder: a listing has no cancellation');
		if (outcome.kind === 'unfinished') return { kind: 'refused', problem: `maxon test could not list ${folder}: ${outcome.reason}${compilerSaid(outcome)}` };

		if (!printedDocument(outcome.code)) {
			return { kind: 'refused', problem: `maxon test could not list ${folder} (${undocumentedExit(outcome.code)})${compilerSaid(outcome)}` };
		}

		try {
			return { kind: 'listed', roots: parseTestListDocument(outcome.stdout, folder) };
		} catch (err) {
			return { kind: 'refused', problem: `maxon test listed ${folder} in a document this extension could not read: ${err}` };
		}
	}

	function rootLabel(root: string): string {
		const uri = vscode.Uri.file(root);
		const folder = vscode.workspace.getWorkspaceFolder(uri);
		if (folder && pathKey(folder.uri.fsPath) === pathKey(root)) return folder.name;
		return vscode.workspace.asRelativePath(uri, (vscode.workspace.workspaceFolders?.length ?? 0) > 1);
	}

	function itemFor(id: string, label: string, uri: vscode.Uri, siblings: vscode.TestItemCollection): vscode.TestItem {
		const item = siblings.get(id) ?? controller.createTestItem(id, label, uri);
		item.label = label;
		return item;
	}

	function rootItem(root: string, problem: string | undefined, files: Map<string, DeclaredTest[]>): vscode.TestItem {
		const uri = vscode.Uri.file(root);
		const item = itemFor(uri.toString(), rootLabel(root), uri, controller.items);
		item.error = problem;

		const fileItems = [...files].map(([file, tests]) => {
			const fileUri = vscode.Uri.file(file);
			const fileItem = itemFor(fileUri.toString(), reportedPath(file, root), fileUri, item.children);
			fileItem.children.replace(tests.map(test => {
				const testItem = itemFor(testKey(test.file, test.name), test.name, fileUri, fileItem.children);
				const position = new vscode.Position(test.line - 1, 0);
				testItem.range = new vscode.Range(position, position);
				return testItem;
			}));
			return fileItem;
		});
		item.children.replace(fileItems);
		return item;
	}

	/** Shows what every folder's last listing reported: a root two folders list is one node. */
	function showListings(): void {
		interface Gathered { root: string; whole: boolean; problems: string[]; files: Map<string, DeclaredTest[]>; ids: Set<string>; }
		const gathered = new Map<string, Gathered>();
		const gather = (root: string): Gathered => {
			const key = pathKey(root);
			let entry = gathered.get(key);
			if (!entry) {
				entry = { root, whole: false, problems: [], files: new Map(), ids: new Set() };
				gathered.set(key, entry);
			}
			return entry;
		};

		for (const { folder, listing } of listings.values()) {
			if (listing.kind === 'refused') {
				gather(folder).problems.push(listing.problem);
				continue;
			}

			for (const listed of listing.roots) {
				const entry = gather(listed.root);
				if (listed.kind === 'refused') {
					entry.problems.push(listed.problem);
					continue;
				}

				entry.whole ||= listsWholeRoot(folder, listed.root);
				// A test that `#if` leaves out of this target's build has nothing a run could select.
				for (const test of listed.tests.filter(one => !one.leftOut)) {
					const id = testKey(test.file, test.name);
					if (entry.ids.has(id)) continue;

					entry.ids.add(id);
					const tests = entry.files.get(test.file) ?? [];
					if (test.select === undefined) throw new Error(`showListings: selectable test '${test.name}' has no select token`);
					tests.push({ file: test.file, name: test.name, line: test.line, root: listed.root, select: test.select });
					entry.files.set(test.file, tests);
				}
			}
		}

		declared.clear();
		shownRoots.clear();
		const items: vscode.TestItem[] = [];
		for (const [key, entry] of gathered) {
			if (entry.problems.length === 0 && entry.files.size === 0) continue;

			for (const problem of entry.problems) log(problem);
			const item = rootItem(entry.root, entry.problems.length > 0 ? entry.problems.join('\n') : undefined, entry.files);
			items.push(item);
			shownRoots.set(key, { root: entry.root, whole: entry.whole, item });
			for (const tests of entry.files.values()) {
				for (const test of tests) declared.set(testKey(test.file, test.name), test);
			}
		}
		controller.items.replace(items);
	}

	async function discoveryCompiler(): Promise<string | undefined> {
		const refusal = untrustedRefusal(vscode.workspace.isTrusted);
		if (refusal) {
			log(`The Test Explorer lists no test: ${refusal}`);
			return undefined;
		}

		let session: SessionCompiler | undefined;
		try {
			session = await sessionCompiler();
		} catch (err) {
			log(`The Test Explorer could not learn which compiler lists the tests: ${err instanceof Error ? err.message : err}`);
			return undefined;
		}

		if (!session) log(`The Test Explorer lists no test: ${NoCompilerMessage}`);
		return session?.path;
	}

	function workspaceFolders(): string[] {
		return (vscode.workspace.workspaceFolders ?? []).map(folder => folder.uri.fsPath);
	}

	/** Lists each folder with one process, and forgets the folders the workspace no longer has. */
	async function scanFolders(folders: string[]): Promise<void> {
		const open = new Set(workspaceFolders().map(pathKey));
		for (const key of [...listings.keys()]) {
			if (!open.has(key)) listings.delete(key);
		}

		const compiler = await discoveryCompiler();
		if (compiler) {
			const scanned = folders.filter(folder => open.has(pathKey(folder)));
			const listed = await Promise.all(scanned.map(folder => listFolder(compiler, folder)));
			scanned.forEach((folder, i) => listings.set(pathKey(folder), { folder, listing: listed[i] }));
		}

		showListings();
		log(`Listed ${declared.size} test(s) across ${shownRoots.size} root(s)`);
	}

	// Discovery runs one pass at a time, since each pass reads and writes the tree. At most one scan of
	// every folder waits, which a refresh joins, so it resolves only after a scan that started once it was asked.
	let lastPass: Promise<void> = Promise.resolve();
	let queuedScan: Promise<void> | undefined;

	function enqueue(pass: () => Promise<void>): Promise<void> {
		lastPass = lastPass.then(pass).catch(err => log(`Test discovery failed: ${err}`));
		return lastPass;
	}

	function discoverAll(): Promise<void> {
		if (queuedScan) return queuedScan;

		const scan = enqueue(() => {
			queuedScan = undefined;
			return scanFolders(workspaceFolders());
		});
		queuedScan = scan;
		return scan;
	}

	const changedFolders = new Map<string, string>();
	let changeTimer: NodeJS.Timeout | undefined;

	// A file of tests, a marker or a project file changes what its folder's listing reports.
	function noteChanged(uri: vscode.Uri): void {
		const folder = vscode.workspace.getWorkspaceFolder(uri);
		if (!folder) return;

		changedFolders.set(pathKey(folder.uri.fsPath), folder.uri.fsPath);
		if (changeTimer) clearTimeout(changeTimer);
		changeTimer = setTimeout(() => {
			changeTimer = undefined;
			const folders = [...changedFolders.values()];
			changedFolders.clear();
			void enqueue(() => scanFolders(folders));
		}, ChangeSettleMs);
	}

	controller.refreshHandler = () => discoverAll();

	const watchers = [TestFileGlob, IgnoreMarkerGlob, ProjectFileGlob].map(glob => {
		const watcher = vscode.workspace.createFileSystemWatcher(glob);
		watcher.onDidCreate(noteChanged);
		watcher.onDidChange(noteChanged);
		watcher.onDidDelete(noteChanged);
		return watcher;
	});
	const folderChanges = vscode.workspace.onDidChangeWorkspaceFolders(change => {
		void enqueue(() => scanFolders(change.added.map(folder => folder.uri.fsPath)));
	});

	const rootCommands = new Map<string, Promise<void>>();
	const runProfile = controller.createRunProfile('Run', vscode.TestRunProfileKind.Run, (request, token) => startTestRun(request, token), true);
	const debugProfile = controller.createRunProfile('Debug', vscode.TestRunProfileKind.Debug, (request, token) => startTestDebug(request, token), false);

	// A debug build of one root writes the one binary that `--list --build` reports in its `.maxon/test/`, so two run one
	// after the other; a run stages and builds in a directory of its own, and needs no turn.
	function exclusivelyInRoot<T>(root: string, work: () => Promise<T>): Promise<T> {
		const key = pathKey(root);
		const previous = rootCommands.get(key) ?? Promise.resolve();
		const result = previous.then(work);
		const settled = result.then(() => undefined, () => undefined);

		rootCommands.set(key, settled);
		void settled.then(() => {
			if (rootCommands.get(key) === settled) rootCommands.delete(key);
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

			let deadlineMs: number | undefined;
			try {
				deadlineMs = runDeadlineMs();
			} catch (err) {
				erroredAll(run, requested, err instanceof Error ? err.message : String(err));
				return;
			}

			for (const item of requested) run.enqueued(item);

			for (const rootRun of groupByRoot(requested)) {
				if (token.isCancellationRequested) break;
				await runRoot(session.path, rootRun, run, token, deadlineMs);
			}
		} catch (err) {
			log(`Test run failed: ${err}`);
			run.appendOutput(`Test run failed: ${err}\r\n`);
		} finally {
			run.end();
		}
	}

	async function startTestDebug(request: vscode.TestRunRequest, token: vscode.CancellationToken): Promise<void> {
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
				erroredAll(run, requested, `Could not learn which compiler debugs the tests: ${err instanceof Error ? err.message : err}`);
				return;
			}

			if (!session) {
				erroredAll(run, requested, NoCompilerMessage);
				return;
			}

			for (const item of requested) run.enqueued(item);

			for (const item of requested) {
				if (token.isCancellationRequested) break;
				const test = declaredTest(item);
				const folder = vscode.workspace.getWorkspaceFolder(vscode.Uri.file(test.root));
				run.started(item);

				const outcome = await exclusivelyInRoot(test.root, () => debugTestToVerdict(
					folder,
					{ name: `Debug ${test.name}`, path: test.root, select: test.select },
					{ testRun: run },
					token
				));

				switch (outcome.kind) {
					case 'cancelled':
						return;
					case 'ended':
						run.errored(item, new vscode.TestMessage(outcome.reason));
						break;
					case 'verdict':
						applyDebugVerdict(run, item, outcome.verdict);
						break;
					default:
						throw new Error(`startTestDebug: unhandled debug outcome ${JSON.stringify(outcome)}`);
				}
			}
		} catch (err) {
			log(`Debug test run failed: ${err}`);
			run.appendOutput(`Debug test run failed: ${err}\r\n`);
		} finally {
			run.end();
		}
	}

	/** The listed tests at or below the items the request includes, less those it excludes. */
	function requestedTests(request: vscode.TestRunRequest): vscode.TestItem[] {
		const excluded = new Set((request.exclude ?? []).map(item => item.id));
		const out = new Map<string, vscode.TestItem>();
		const take = (item: vscode.TestItem): void => {
			if (excluded.has(item.id)) return;

			if (declared.has(item.id)) {
				out.set(item.id, item);
				return;
			}
			childList(item).forEach(take);
		};

		if (request.include) {
			request.include.forEach(take);
		} else {
			controller.items.forEach(take);
		}
		return [...out.values()];
	}

	interface RootRun {
		root: string;
		tests: vscode.TestItem[];
		filter: string | undefined;
	}

	function groupByRoot(requested: vscode.TestItem[]): RootRun[] {
		const requestedIds = new Set(requested.map(item => item.id));
		const groups = new Map<string, vscode.TestItem[]>();
		for (const item of requested) {
			const key = pathKey(declaredTest(item).root);
			const group = groups.get(key) ?? [];
			group.push(item);
			groups.set(key, group);
		}

		return [...groups].map(([key, tests]) => {
			const shown = shownRoots.get(key);
			if (!shown) throw new Error(`groupByRoot: the root of '${tests[0].label}' is not shown`);

			const wholeFiles: string[] = [];
			const testNames: string[] = [];
			for (const fileItem of childList(shown.item)) {
				const fileTests = childList(fileItem).filter(child => requestedIds.has(child.id));
				if (fileTests.length > 0 && fileTests.length === fileItem.children.size) {
					wholeFiles.push(reportedPath(declaredTest(fileTests[0]).file, shown.root));
				} else {
					testNames.push(...fileTests.map(child => declaredTest(child).name));
				}
			}

			// A root runs unfiltered only when a listing named all of its tests and every one is requested.
			const wholeRoot = shown.whole && testNames.length === 0 && wholeFiles.length === shown.item.children.size;
			return { root: shown.root, tests, filter: testFilterFor({ wholeFiles, testNames }, wholeRoot) };
		});
	}

	function declaredTest(item: vscode.TestItem): DeclaredTest {
		const test = declared.get(item.id);
		if (!test) throw new Error(`The test item '${item.label}' is not a listed test`);
		return test;
	}

	async function runTestCommand(compiler: string, rootRun: RootRun, run: vscode.TestRun, token: vscode.CancellationToken, deadlineMs: number | undefined): Promise<CompilerExit | undefined> {
		const args = [TestCommand, rootRun.root, JsonFlag];
		if (rootRun.filter !== undefined) args.push(`${FilterFlag}${rootRun.filter}`);

		log(`Running ${compiler} ${args.join(' ')} in ${rootRun.root}`);
		run.appendOutput(`${CommandEchoPrefix}${compiler} ${args.join(' ')}\r\n`);

		const outcome = await runCompiler({ compiler, args, cwd: rootRun.root, token, deadlineMs, onStderrLine: line => appendRunOutput(run, line) });
		switch (outcome.kind) {
			case 'exited':
				return outcome;
			case 'cancelled':
				if (outcome.unended !== undefined) log(`maxon test was stopped, but ${outcome.unended}`);
				return undefined;
			case 'failedToStart':
				erroredAll(run, rootRun.tests, `Could not run ${compiler}: ${outcome.error}`);
				return undefined;
			case 'unfinished':
				erroredAll(run, rootRun.tests, `maxon test did not finish: ${outcome.reason}${compilerSaid(outcome)}`);
				return undefined;
			default:
				throw new Error(`runTestCommand: unhandled compiler outcome ${JSON.stringify(outcome)}`);
		}
	}

	async function runRoot(compiler: string, rootRun: RootRun, run: vscode.TestRun, token: vscode.CancellationToken, deadlineMs: number | undefined): Promise<void> {
		for (const item of rootRun.tests) run.started(item);

		const outcome = await runTestCommand(compiler, rootRun, run, token, deadlineMs);
		if (!outcome) return;

		if (!printedDocument(outcome.code)) {
			erroredAll(run, rootRun.tests, `maxon test could not run the tests (${undocumentedExit(outcome.code)})${compilerSaid(outcome)}`);
			return;
		}

		let document: TestRunDocument;
		try {
			document = parseTestRunDocument(outcome.stdout);
		} catch (err) {
			erroredAll(run, rootRun.tests, `maxon test exited with code ${outcome.code} without a report this extension could read: ${err}\n${outcome.stdout.trim()}`);
			return;
		}

		if (pathKey(document.root) !== pathKey(rootRun.root)) {
			erroredAll(run, rootRun.tests, `maxon test compiled these tests from ${document.root}, not from ${rootRun.root} where it listed them, so the tests are listed again. Run them once that is done.`);
			void discoverAll();
			return;
		}

		reportResults(document, rootRun, run);
	}

	function reportResults(document: TestRunDocument, rootRun: RootRun, run: vscode.TestRun): void {
		const byKey = new Map(rootRun.tests.map(item => [item.id, item] as const));
		const reported = new Set<vscode.TestItem>();

		for (const result of document.results) {
			const item = byKey.get(resultKey(result, rootRun.root));
			if (!item) continue;

			reported.add(item);
			if (result.output) {
				run.appendOutput(result.output.replace(/\r?\n/g, '\r\n') + '\r\n', itemLocation(item), item);
			}
			applyVerdict(run, item, verdictFor(result, rootRun.root));
		}

		for (const item of rootRun.tests) {
			if (reported.has(item)) continue;

			if (document.reason) {
				run.errored(item, new vscode.TestMessage(`maxon test ran nothing: ${document.reason}`));
			} else {
				run.errored(item, new vscode.TestMessage('maxon test reported no result for this test. It compiles the files as saved on disk, so a test that is unsaved or was renamed is not among its results.'));
			}
		}
	}

	const disposables: vscode.Disposable[] = [
		controller,
		...watchers,
		folderChanges,
		{ dispose: () => { if (changeTimer) clearTimeout(changeTimer); } }
	];
	return { controller, runProfile, debugProfile, discover: discoverAll, registration: new vscode.Disposable(() => disposables.forEach(d => d.dispose())) };
}

function applyDebugVerdict(run: vscode.TestRun, item: vscode.TestItem, verdict: 'passed' | 'failed' | 'leaked' | 'errored'): void {
	const location = itemLocation(item);
	const messageWithLocation = (text: string): vscode.TestMessage => {
		const msg = new vscode.TestMessage(text);
		msg.location = location;
		return msg;
	};

	switch (verdict) {
		case 'passed':
			run.passed(item);
			return;
		case 'failed':
			run.failed(item, messageWithLocation('Test failed'));
			return;
		case 'leaked':
			run.failed(item, messageWithLocation('Leaked: the test held an allocation at exit.'));
			return;
		case 'errored':
			run.errored(item, messageWithLocation('Test errored or crashed during debugging.'));
			return;
		default:
			throw new Error(`applyDebugVerdict: unhandled verdict ${String(verdict)}`);
	}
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
