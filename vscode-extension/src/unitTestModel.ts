import * as path from 'path';
import { ExitOnStdinEofFlag } from './compilerProcess';
import { absoluteRoot, isLineNumber, isObject, parseDocumentObject } from './jsonDocument';

// Everything the Test Explorer decides about `maxon test` that does not need VS Code, so it runs under
// plain mocha. Which tests a file holds and the root they run from are the compiler's answers, read
// from `--list --json` and `--json`: nothing here works either out.

const caseInsensitivePaths = process.platform === 'win32' || process.platform === 'darwin';

/** A path as an identity: resolved, and case-folded where the host's filesystem folds case. */
export function pathKey(file: string): string {
	const resolved = path.resolve(file);
	return caseInsensitivePaths ? resolved.toLowerCase() : resolved;
}

/** `maxon test`'s exit codes. Any other code means no document was printed. */
export enum TestProjectExitCode {
	/** Every selected test passed, or `--list` listed one. */
	AllPassed = 0,
	/** A test did not pass, or no test was found — the document says which. */
	TestsFailed = 1,
	/** A command line refused before the command ran, or a run that could not happen. */
	Refused = 2
}

export function printedDocument(code: number | null): boolean {
	return code === TestProjectExitCode.AllPassed || code === TestProjectExitCode.TestsFailed;
}

/** The exit that stands for a `maxon test` that printed no document: the extension gives a compiler no command line it refuses, but an older one does. */
export function undocumentedExit(code: number | null): string {
	if (code !== TestProjectExitCode.Refused) return `exit code ${code}`;

	return `exit code ${code}: it refused the command line or could not run, and a compiler older than this extension works with refuses ${ExitOnStdinEofFlag}, so install the current Maxon if yours is one`;
}

// ---------------------------------------------------------------------------------------------------------
// The `--list --json` listing
// ---------------------------------------------------------------------------------------------------------

const ListCommand = 'maxon test --list --json';

export interface ListedTest {
	/** The absolute path of the file that declares the test. */
	file: string;
	name: string;
	/** One-based: the line of the declaration. */
	line: number;
	/** `#if` leaves the test out of this target's build, so no run can select it. */
	leftOut: boolean;
	/** The `--select=` token `maxon test --list --json` reported, absent when `leftOut`. */
	select?: string;
}

/** One entry of the listing's `roots`: a project whose files of tests the listed directory holds. */
export type ListedRoot =
	| { kind: 'listed'; root: string; tests: ListedTest[]; }
	| { kind: 'refused'; root: string; problem: string; };

/**
 * The `roots` of the one JSON document `maxon test <directory> --list --json` printed on stdout, run in
 * `listedIn`, which the paths of its tests are below. Throws on anything else.
 */
export function parseTestListDocument(stdout: string, listedIn: string): ListedRoot[] {
	const parsed = parseDocumentObject(stdout, ListCommand);
	if (!Array.isArray(parsed.roots)) {
		throw new Error(`${ListCommand} printed JSON without a "roots" array`);
	}

	return parsed.roots.map((entry: unknown): ListedRoot => {
		if (!isObject(entry)) throw new Error(`${ListCommand} listed a root that is not an object: ${JSON.stringify(entry)}`);

		const root = absoluteRoot(entry, ListCommand);
		if (typeof entry.refused === 'string' && entry.tests === undefined) {
			return { kind: 'refused', root, problem: entry.refused };
		}
		if (!Array.isArray(entry.tests) || entry.refused !== undefined) {
			throw new Error(`${ListCommand} listed the root ${root} with neither its "tests" nor why it was "refused"`);
		}

		return { kind: 'listed', root, tests: entry.tests.map(listed => listedTest(listed, listedIn)) };
	});
}

function listedTest(listed: unknown, listedIn: string): ListedTest {
	if (!isObject(listed) || typeof listed.file !== 'string' || typeof listed.name !== 'string' || !isLineNumber(listed.line)) {
		throw new Error(`${ListCommand} listed a test without file, name and line: ${JSON.stringify(listed)}`);
	}

	const leftOut = listed.leftOut === true;
	if (leftOut === (typeof listed.select === 'string')) {
		throw new Error(`${ListCommand} listed a test that is neither selectable nor left out: ${JSON.stringify(listed)}`);
	}

	return {
		file: path.resolve(listedIn, listed.file),
		name: listed.name,
		line: listed.line,
		leftOut,
		select: leftOut ? undefined : listed.select as string
	};
}

/**
 * A listing made in `listedIn` names every test of `root` when the root is at or below it; one made
 * below the root names only the tests below `listedIn`.
 */
export function listsWholeRoot(listedIn: string, root: string): boolean {
	const fromListing = path.relative(pathKey(listedIn), pathKey(root));
	return fromListing !== '..' && !fromListing.startsWith(`..${path.sep}`) && !path.isAbsolute(fromListing);
}

/**
 * A file as a run made in `root` reports it, and so as its `--filter` matches it: below the root, with
 * forward slashes on every host (`reportPathDisplay` in the compiler's driver).
 */
export function reportedPath(file: string, root: string): string {
	return path.relative(root, file).split(path.sep).join('/');
}

// ---------------------------------------------------------------------------------------------------------
// The `--json` report
// ---------------------------------------------------------------------------------------------------------

const RunCommand = 'maxon test --json';

export type TestState = 'passed' | 'failed' | 'crashed' | 'timedOut' | 'didNotRun' | 'leaked';

export interface ThrownError {
	errorType: string;
	errorCase: string;
	/** Below the directory the run ran in. */
	file: string;
	line: number;
}

/** Where the operation of a test's body is whose failure ended the test; its file is below the run's directory. */
export interface FailedAt {
	file: string;
	line: number;
}

export interface TestResult {
	/** As the compiler spells it below the directory the run ran in. */
	file: string;
	name: string;
	line: number;
	state: TestState;
	nanos?: number;
	output?: string;
	/** Where the verdict is from, where it is not that of the process the test first ran in. */
	note?: string;
	threw?: ThrownError;
	failedAt?: FailedAt;
}

export interface TestRunDocument {
	/** The absolute root of the project the run compiled the tests from. */
	root: string;
	/** Why nothing ran, when nothing did. */
	reason?: string;
	results: TestResult[];
}

const KNOWN_STATES: ReadonlySet<string> = new Set<TestState>(['passed', 'failed', 'crashed', 'timedOut', 'didNotRun', 'leaked']);

/** The one JSON document `maxon test --json` prints on stdout. Throws on anything else. */
export function parseTestRunDocument(stdout: string): TestRunDocument {
	const parsed = parseDocumentObject(stdout, RunCommand);
	if (!Array.isArray(parsed.results)) {
		throw new Error(`${RunCommand} printed JSON without a "results" array`);
	}
	const root = absoluteRoot(parsed, RunCommand);

	if (parsed.reason !== undefined && typeof parsed.reason !== 'string') {
		throw new Error(`${RunCommand} printed a "reason" that is not text: ${JSON.stringify(parsed.reason)}`);
	}

	const results = parsed.results.map((result: unknown): TestResult => {
		if (!isObject(result) || typeof result.file !== 'string' || typeof result.name !== 'string'
			|| typeof result.state !== 'string' || !isLineNumber(result.line)) {
			throw new Error(`${RunCommand} printed a result without file, name, line and state: ${JSON.stringify(result)}`);
		}
		if (!KNOWN_STATES.has(result.state)) {
			throw new Error(`${RunCommand} reported the unknown state '${result.state}' for '${result.name}'`);
		}
		if (result.note !== undefined && typeof result.note !== 'string') {
			throw new Error(`${RunCommand} printed a "note" that is not text: ${JSON.stringify(result.note)}`);
		}
		if (result.threw !== undefined && !isThrownError(result.threw)) {
			throw new Error(`${RunCommand} reported a thrown error without its type, case, file and line: ${JSON.stringify(result.threw)}`);
		}
		if (result.failedAt !== undefined && !isFailedAt(result.failedAt)) {
			throw new Error(`${RunCommand} reported a "failedAt" without its file and line: ${JSON.stringify(result.failedAt)}`);
		}

		return {
			file: result.file,
			name: result.name,
			line: result.line,
			state: result.state as TestState,
			nanos: typeof result.nanos === 'number' ? result.nanos : undefined,
			output: typeof result.output === 'string' ? result.output : undefined,
			note: result.note,
			threw: result.threw,
			failedAt: result.failedAt
		};
	});

	return { root, reason: parsed.reason, results };
}

function isFailedAt(value: unknown): value is FailedAt {
	return isObject(value) && typeof value.file === 'string' && isLineNumber(value.line);
}

function isThrownError(value: unknown): value is ThrownError {
	return isObject(value) && isFailedAt(value) && typeof value.errorType === 'string' && typeof value.errorCase === 'string';
}

export interface SourceLocation {
	file: string;
	/** Zero-based. */
	line: number;
}

export type TestVerdict =
	| { kind: 'passed'; durationMs?: number; }
	| { kind: 'failed' | 'errored'; message: string; durationMs?: number; location?: SourceLocation; };

const NANOS_PER_MILLISECOND = 1_000_000;

const STATE_PREAMBLE: Record<Exclude<TestState, 'passed' | 'failed'>, string> = {
	crashed: 'Crashed: the test took its process down before it finished.',
	timedOut: 'Timed out: the test was still running when its process reached the timeout, and was killed.',
	didNotRun: 'Did not run: the process this test was selected for died before reaching it.',
	leaked: 'Leaked: the test held an allocation at exit.'
};

/**
 * What VS Code is told about one result of a run made in `runDirectory`, which the report's paths are
 * below. A failure the report names no `failedAt` for has no location of its own: the caller points at
 * the test's declaration.
 */
export function verdictFor(result: TestResult, runDirectory: string): TestVerdict {
	const durationMs = result.nanos === undefined ? undefined : result.nanos / NANOS_PER_MILLISECOND;

	if (result.state === 'passed') {
		return { kind: 'passed', durationMs };
	}

	const details: string[] = [];
	if (result.state !== 'failed') details.push(STATE_PREAMBLE[result.state]);
	if (result.note) details.push(result.note);
	if (result.threw) {
		details.push(`Threw ${result.threw.errorType}.${result.threw.errorCase} at ${result.threw.file}:${result.threw.line}`);
	}
	if (result.output) details.push(result.output);
	if (details.length === 0) details.push('Test failed');

	return {
		kind: result.state === 'didNotRun' ? 'errored' : 'failed',
		message: details.join('\n'),
		durationMs,
		location: result.failedAt && { file: path.resolve(runDirectory, result.failedAt.file), line: result.failedAt.line - 1 }
	};
}

/** The identity a result and a listed test share: the declaring file and the test's name. */
export function testKey(file: string, name: string): string {
	return JSON.stringify([pathKey(file), name]);
}

/** The key of a listed or reported test, whose `file` is below the directory `maxon test` ran in. */
export function resultKey(result: { file: string; name: string; }, runDirectory: string): string {
	return testKey(path.resolve(runDirectory, result.file), result.name);
}

// ---------------------------------------------------------------------------------------------------------
// Selecting part of a root
// ---------------------------------------------------------------------------------------------------------

export interface FilterSelection {
	/** Files whose every test is requested, spelled as a run of the root reports them. */
	wholeFiles: string[];
	/** Tests requested from files not requested whole. */
	testNames: string[];
}

/**
 * The `--filter` value selecting at least the requested tests, or undefined when every test of the root
 * is requested.
 *
 * The compiler matches each comma-separated pattern as a case-insensitive substring of a test's name or its
 * reported path. A name holding a comma is split into parts that each still match it, so the selection is a
 * superset of what was asked; results are matched back by file and name, never by the filter.
 */
export function testFilterFor(selection: FilterSelection, wholeRoot: boolean): string | undefined {
	if (wholeRoot) return undefined;

	const patterns = [...selection.wholeFiles, ...selection.testNames];
	if (patterns.length === 0) {
		throw new Error('testFilterFor: a run of part of a root selected no test');
	}
	return patterns.join(',');
}
