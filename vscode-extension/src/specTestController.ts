import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import * as vscode from 'vscode';
import { NoCompilerMessage } from './compilerLocator';
import { log } from './logger';
import { SessionCompilerSource, specTestProgram } from './sessionCompiler';
import {
	ListedSpecTest,
	parseSpecListDocument,
	parseSpecResults,
	SpecFileSelection,
	specFilters,
	SpecListDocument,
	SpecResult
} from './specTestModel';
import { compilerSaid, ListingDeadlineMs, runCompiler } from './compilerProcess';
import { appendRunOutput, childList, runDeadlineMs } from './testItems';
import { untrustedRefusal } from './workspaceTrust';

const SpecTestCommand = 'spec-test';
const ListFlag = '--list';
const JsonFlag = '--json';
const OnlyFlag = '--only=';
const FilterFlag = '--filter=';
const SaveResultsFlag = '--save-results=';
const CommandEchoPrefix = '> ';
const SpecFileGlob = '*.md';
const ResultsFileName = 'results.txt';
const ScratchPrefix = 'maxon-spec-results-';

interface SpecRunCompiler {
	binary: string;
	cwd: string;
}

export interface SpecTestController {
	controller: vscode.TestController;
	runProfile: vscode.TestRunProfile;
	/** Lists the suite again; resolves once the tree holds the listing. */
	discover(): Promise<void>;
}

/** The language spec suite of the checkout `maxon/compiler` names, listed and run by the maxon-dev it names. */
export function registerSpecTestController(checkout: string, sessionCompiler: SessionCompilerSource): SpecTestController & { registration: vscode.Disposable; } {
	const controller = vscode.tests.createTestController('maxonSpecTests', 'Maxon Spec Suite');

	const fileItems = new Map<string, vscode.TestItem>();
	const listedById = new Map<string, ListedSpecTest>();
	let watcher: vscode.FileSystemWatcher | undefined;
	let watchedRoot: string | undefined;

	const runProfile = controller.createRunProfile('Maxon Compiler', vscode.TestRunProfileKind.Run, (req, tok) => runHandler(req, tok), true);

	async function specRunCompiler(): Promise<SpecRunCompiler> {
		const session = await sessionCompiler();
		if (!session) {
			throw new Error(NoCompilerMessage);
		}

		if (session.checkout !== checkout) {
			throw new Error(`The language server's session is for ${session.checkout ?? 'no checkout'}, not ${checkout}.`);
		}

		return { binary: specTestProgram(session, fs.existsSync), cwd: checkout };
	}

	async function listSuite(compiler: SpecRunCompiler, only: string[]): Promise<SpecListDocument> {
		const args = [SpecTestCommand, ...only.map(file => `${OnlyFlag}${file}`), ListFlag, JsonFlag];
		const outcome = await runCompiler({ compiler: compiler.binary, args, cwd: compiler.cwd, deadlineMs: ListingDeadlineMs });
		if (outcome.kind === 'failedToStart') throw new Error(`Could not run ${compiler.binary}: ${outcome.error}`);
		if (outcome.kind === 'cancelled') throw new Error('listSuite: a listing has no cancellation');
		if (outcome.kind === 'unfinished') throw new Error(`spec-test could not list the suite: ${outcome.reason}${compilerSaid(outcome)}`);
		if (outcome.code !== 0) throw new Error(`spec-test could not list the suite (exit code ${outcome.code})${compilerSaid(outcome)}`);

		return parseSpecListDocument(outcome.stdout);
	}

	/** Shows the listed tests, file by file; a file of `only` the listing does not name leaves the tree. */
	function showListing(document: SpecListDocument, only: string[] | undefined): void {
		const byFile = new Map<string, ListedSpecTest[]>();
		for (const test of document.tests) {
			const tests = byFile.get(test.file) ?? [];
			tests.push(test);
			byFile.set(test.file, tests);
		}

		const replaced = only ?? [...fileItems.keys()];
		for (const file of replaced) {
			if (!byFile.has(file)) removeFile(file);
		}

		for (const [file, tests] of byFile) showFile(document.root, file, tests);
		watchRoot(document.root);
	}

	function showFile(root: string, file: string, tests: ListedSpecTest[]): void {
		const uri = vscode.Uri.file(path.join(root, file));
		let fileItem = fileItems.get(file);
		if (!fileItem) {
			fileItem = controller.createTestItem(file, file, uri);
			controller.items.add(fileItem);
			fileItems.set(file, fileItem);
		}
		fileItem.description = tests[0].feature;

		for (const child of childList(fileItem)) listedById.delete(child.id);

		const children = tests.map(test => {
			const item = fileItem.children.get(test.key) ?? controller.createTestItem(test.key, test.name, uri);
			const position = new vscode.Position(test.line - 1, 0);
			item.range = new vscode.Range(position, position);
			item.description = test.leftOut;
			listedById.set(test.key, test);
			return item;
		});
		fileItem.children.replace(children);
	}

	function removeFile(file: string): void {
		const fileItem = fileItems.get(file);
		if (!fileItem) return;

		for (const child of childList(fileItem)) listedById.delete(child.id);
		controller.items.delete(fileItem.id);
		fileItems.delete(file);
	}

	// The listing names the spec directory, so the watcher follows its `root`.
	function watchRoot(root: string): void {
		if (watchedRoot === root) return;

		watcher?.dispose();
		watchedRoot = root;
		watcher = vscode.workspace.createFileSystemWatcher(new vscode.RelativePattern(root, SpecFileGlob));
		watcher.onDidChange(uri => void relist(uri));
		watcher.onDidCreate(uri => void relist(uri));
		watcher.onDidDelete(uri => removeFile(path.basename(uri.fsPath)));
	}

	async function relist(uri: vscode.Uri): Promise<void> {
		const file = path.basename(uri.fsPath);
		try {
			showListing(await listSuite(await specRunCompiler(), [file]), [file]);
		} catch (err) {
			log(`Could not list the spec tests of ${uri.fsPath}: ${err instanceof Error ? err.message : err}`);
		}
	}

	async function discover(): Promise<void> {
		try {
			const document = await listSuite(await specRunCompiler(), []);
			showListing(document, undefined);
			log(`Listed ${document.tests.length} spec test(s) across ${fileItems.size} spec file(s)`);
		} catch (err) {
			log(`Could not list the spec suite: ${err instanceof Error ? err.message : err}`);
		}
	}

	controller.refreshHandler = () => discover();
	void discover();

	async function runHandler(request: vscode.TestRunRequest, token: vscode.CancellationToken): Promise<void> {
		const run = controller.createTestRun(request);
		const requested = collectRequested(request);

		try {
			if (requested.items.length === 0) return;

			const refusal = untrustedRefusal(vscode.workspace.isTrusted);
			if (refusal) {
				erroredAll(run, requested.items, refusal);
				return;
			}

			let compiler: SpecRunCompiler;
			try {
				compiler = await specRunCompiler();
			} catch (err) {
				erroredAll(run, requested.items, `Could not learn which compiler runs the spec suite: ${err instanceof Error ? err.message : err}`);
				return;
			}

			let deadlineMs: number | undefined;
			try {
				deadlineMs = runDeadlineMs();
			} catch (err) {
				erroredAll(run, requested.items, err instanceof Error ? err.message : String(err));
				return;
			}

			for (const item of requested.items) run.enqueued(item);
			await runSelection(compiler, requested, run, token, deadlineMs);
		} catch (err) {
			log(`Spec run failed: ${err}`);
			run.appendOutput(`Spec run failed: ${err}\r\n`);
		} finally {
			run.end();
		}
	}

	interface RequestedTests {
		items: vscode.TestItem[];
		files: SpecFileSelection[];
		wholeSuite: boolean;
	}

	function collectRequested(request: vscode.TestRunRequest): RequestedTests {
		const excluded = new Set((request.exclude ?? []).map(item => item.id));
		const seeds: vscode.TestItem[] = [];
		if (request.include) {
			seeds.push(...request.include);
		} else {
			controller.items.forEach(item => seeds.push(item));
		}

		const byFile = new Map<string, Map<string, vscode.TestItem>>();
		for (const seed of seeds) {
			if (excluded.has(seed.id)) continue;

			const tests = listedById.has(seed.id) ? [seed] : childList(seed).filter(child => !excluded.has(child.id));
			for (const item of tests) {
				const file = listedTest(item).file;
				const chosen = byFile.get(file) ?? new Map<string, vscode.TestItem>();
				chosen.set(item.id, item);
				byFile.set(file, chosen);
			}
		}

		const files: SpecFileSelection[] = [];
		const items: vscode.TestItem[] = [];
		for (const [file, chosen] of byFile) {
			const fileItem = fileItems.get(file);
			if (!fileItem) throw new Error(`collectRequested: '${file}' is no listed spec file`);

			files.push({ whole: chosen.size === fileItem.children.size, tests: [...chosen.values()].map(listedTest) });
			items.push(...chosen.values());
		}

		const wholeSuite = byFile.size === fileItems.size && files.every(file => file.whole);
		return { items, files, wholeSuite };
	}

	function listedTest(item: vscode.TestItem): ListedSpecTest {
		const test = listedById.get(item.id);
		if (!test) throw new Error(`The spec test item '${item.label}' is not a listed test`);
		return test;
	}

	async function runSelection(compiler: SpecRunCompiler, requested: RequestedTests, run: vscode.TestRun, token: vscode.CancellationToken, deadlineMs: number | undefined): Promise<void> {
		const scratch = fs.mkdtempSync(path.join(os.tmpdir(), ScratchPrefix));
		try {
			const resultsFile = path.join(scratch, ResultsFileName);
			const args = [
				SpecTestCommand,
				...specFilters(requested.files, requested.wholeSuite).map(filter => `${FilterFlag}${filter}`),
				`${SaveResultsFlag}${resultsFile}`
			];
			log(`Running ${compiler.binary} ${args.join(' ')} in ${compiler.cwd}`);
			run.appendOutput(`${CommandEchoPrefix}${compiler.binary} ${args.join(' ')}\r\n`);

			for (const item of requested.items) run.started(item);

			const output = (line: string) => appendRunOutput(run, line);
			const outcome = await runCompiler({ compiler: compiler.binary, args, cwd: compiler.cwd, token, deadlineMs, onStdoutLine: output, onStderrLine: output });
			switch (outcome.kind) {
				case 'cancelled':
					if (outcome.unended !== undefined) log(`spec-test was stopped, but ${outcome.unended}`);
					return;
				case 'failedToStart':
					erroredAll(run, requested.items, `Could not run ${compiler.binary}: ${outcome.error}`);
					return;
				case 'unfinished':
					erroredAll(run, requested.items, `spec-test did not finish: ${outcome.reason}${compilerSaid(outcome)}`);
					return;
				case 'exited':
					break;
				default:
					throw new Error(`runSelection: unhandled compiler outcome ${JSON.stringify(outcome)}`);
			}

			let results: SpecResult[];
			try {
				results = parseSpecResults(fs.readFileSync(resultsFile, 'utf8'), resultsFile);
			} catch (err) {
				const reason = err instanceof Error ? err.message : String(err);
				erroredAll(run, requested.items, `spec-test exited with code ${outcome.code} without results this extension could read (${reason})${compilerSaid(outcome)}`);
				return;
			}

			reportResults(results, requested.items, run);
		} finally {
			fs.rmSync(scratch, { recursive: true, force: true });
		}
	}

	function reportResults(results: SpecResult[], items: vscode.TestItem[], run: vscode.TestRun): void {
		const byKey = new Map(results.map(result => [result.key, result]));

		for (const item of items) {
			const result = byKey.get(item.id);
			if (!result) {
				run.errored(item, new vscode.TestMessage('spec-test saved no result for this test.'));
				continue;
			}

			switch (result.outcome) {
				case 'passed':
					run.passed(item);
					break;
				case 'failed': {
					const message = new vscode.TestMessage(result.detail || 'Test failed');
					if (item.uri && item.range) message.location = new vscode.Location(item.uri, item.range);
					run.failed(item, message);
					break;
				}
				case 'skipped':
					run.skipped(item);
					break;
				case 'manual':
					appendRunOutput(run, `${item.id}: run by hand, so spec-test left it out`);
					run.skipped(item);
					break;
				default:
					throw new Error(`reportResults: unhandled spec outcome ${JSON.stringify(result.outcome)}`);
			}
		}
	}

	return {
		controller,
		runProfile,
		discover,
		registration: new vscode.Disposable(() => {
			watcher?.dispose();
			controller.dispose();
		})
	};
}

function erroredAll(run: vscode.TestRun, items: vscode.TestItem[], text: string): void {
	const message = new vscode.TestMessage(text);
	for (const item of items) run.errored(item, message);
}
