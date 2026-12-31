import { absoluteRoot, isLineNumber, isObject, parseDocumentObject } from './jsonDocument';

// Everything the spec suite decides about `maxon-dev spec-test` that does not need VS Code, so it runs under
// plain mocha. The tests are `--list --json`'s, and the results the `--save-results` file's, read in the
// format `specresults` writes and the MCP server reads.

const ListCommand = 'maxon-dev spec-test --list --json';

export interface ListedSpecTest {
	/** The spec file's name, as `--only=` names it. */
	file: string;
	name: string;
	/** One-based: the line of the test's marker. */
	line: number;
	/** The key a file of saved results keeps the test's result under. */
	key: string;
	/** `<spec>/<test>`, what `--filter=` matches. */
	label: string;
	/** Why a run with the same options leaves the test out. */
	leftOut?: string;
	/** The `feature:` its spec file's front matter names, where it names one. */
	feature?: string;
}

export interface SpecListDocument {
	/** The absolute directory of the spec files. */
	root: string;
	tests: ListedSpecTest[];
}

/** The one JSON document `maxon-dev spec-test --list --json` prints on stdout. Throws on anything else. */
export function parseSpecListDocument(stdout: string): SpecListDocument {
	const parsed = parseDocumentObject(stdout, ListCommand);
	if (!Array.isArray(parsed.tests)) {
		throw new Error(`${ListCommand} printed JSON without a "tests" array`);
	}
	const root = absoluteRoot(parsed, ListCommand);

	const tests = parsed.tests.map((listed: unknown): ListedSpecTest => {
		if (!isObject(listed) || typeof listed.file !== 'string' || typeof listed.name !== 'string' || !isLineNumber(listed.line)
			|| typeof listed.key !== 'string' || typeof listed.label !== 'string') {
			throw new Error(`${ListCommand} listed a test without file, name, line, key and label: ${JSON.stringify(listed)}`);
		}
		if (listed.leftOut !== undefined && typeof listed.leftOut !== 'string') {
			throw new Error(`${ListCommand} listed a test whose "leftOut" is not a reason: ${JSON.stringify(listed)}`);
		}
		if (listed.feature !== undefined && typeof listed.feature !== 'string') {
			throw new Error(`${ListCommand} listed a test whose "feature" is not text: ${JSON.stringify(listed)}`);
		}

		return { file: listed.file, name: listed.name, line: listed.line, key: listed.key, label: listed.label, leftOut: listed.leftOut, feature: listed.feature };
	});

	return { root, tests };
}

// ---------------------------------------------------------------------------------------------------------
// The `--save-results` file
// ---------------------------------------------------------------------------------------------------------

const ResultsHeader = 'maxon-spec-results 1';
const ResultsTrailerPrefix = 'end ';
const KeySeparator = ': ';
const FieldSeparator = '\t';
const LineSeparator = '\n';
const ResultFieldCount = 3;
// The header, the trailer and the empty text after the final newline.
const ResultsFrameLines = 3;
const EscapeCharacter = '\\';

const Unescaped: Readonly<Record<string, string>> = { '\\': '\\', n: '\n', r: '\r', t: '\t' };

export type SpecOutcome = 'passed' | 'failed' | 'skipped' | 'manual';

const OutcomeOfTag: Readonly<Record<string, SpecOutcome>> = { P: 'passed', F: 'failed', U: 'skipped', M: 'manual' };

export interface SpecResult {
	/** `file.md: test`, as `--list --json`'s `key`. */
	key: string;
	outcome: SpecOutcome;
	/** What the test says of its result: a failure's reason. */
	detail: string;
}

function unescapedField(text: string): string | undefined {
	let out = '';
	for (let i = 0; i < text.length; i++) {
		if (text[i] !== EscapeCharacter) {
			out += text[i];
			continue;
		}

		const decoded = Unescaped[text[i + 1] ?? ''];
		if (decoded === undefined) return undefined;
		out += decoded;
		i++;
	}
	return out;
}

function isResultKey(key: string): boolean {
	const at = key.indexOf(KeySeparator);
	return at > 0 && at + KeySeparator.length < key.length;
}

/**
 * The rows of a whole file of saved results, named `source` in errors. Throws when the file is not one,
 * or is not whole: a run that did not end leaves its trailer unwritten.
 */
export function parseSpecResults(text: string, source: string): SpecResult[] {
	const lines = text.split(LineSeparator);
	if (lines.length < ResultsFrameLines) throw new Error(`${source} is not a file of results`);

	const tests = lines.length - ResultsFrameLines;
	const trailerAt = lines.length - 2;
	if (lines[0] !== ResultsHeader || lines[trailerAt] !== `${ResultsTrailerPrefix}${tests}` || lines[trailerAt + 1] !== '') {
		throw new Error(`${source} is not a whole file of results: the run that wrote it did not end`);
	}

	const rows: SpecResult[] = [];
	for (let i = 0; i < tests; i++) {
		const lineNumber = i + 2;
		const fields = lines[i + 1].split(FieldSeparator);
		if (fields.length !== ResultFieldCount) {
			throw new Error(`${source}: line ${lineNumber} has ${fields.length} fields, not ${ResultFieldCount}`);
		}

		const [tag, keyField, detailField] = fields;
		const key = unescapedField(keyField);
		const detail = unescapedField(detailField);
		if (key === undefined || detail === undefined) {
			throw new Error(`${source}: line ${lineNumber} has a field that is not written as results are`);
		}

		const outcome = OutcomeOfTag[tag];
		if (outcome === undefined) {
			throw new Error(`${source}: line ${lineNumber} has the tag ${tag}, which no result has`);
		}
		if (!isResultKey(key)) {
			throw new Error(`${source}: line ${lineNumber}: ${key}: names no spec file and test (a row is \`file.md: test\`)`);
		}

		rows.push({ key, outcome, detail });
	}
	return rows;
}

// ---------------------------------------------------------------------------------------------------------
// Selecting part of the suite
// ---------------------------------------------------------------------------------------------------------

export interface SpecFileSelection {
	/** Every test of the file is requested. */
	whole: boolean;
	/** The requested tests, at least one. */
	tests: ListedSpecTest[];
}

/**
 * The `--filter=` values selecting at least the requested tests, none when every listed test is.
 *
 * A pattern matches a label as a substring, so a whole file is the label's part before the test's name
 * (`<spec>/`) and a single test its label; the run may hold more tests than asked, and its results are
 * read back by key.
 */
export function specFilters(selection: SpecFileSelection[], wholeSuite: boolean): string[] {
	if (wholeSuite) return [];

	const filters: string[] = [];
	for (const file of selection) {
		if (file.tests.length === 0) throw new Error('specFilters: a spec file was selected with no test');

		if (file.whole) {
			filters.push(fileFilter(file.tests[0]));
		} else {
			filters.push(...file.tests.map(test => test.label));
		}
	}
	return filters;
}

function fileFilter(test: ListedSpecTest): string {
	const prefixLength = test.label.length - test.name.length;
	if (prefixLength <= 0 || !test.label.endsWith(test.name)) {
		throw new Error(`spec-test listed the label '${test.label}', which does not end in its test's name '${test.name}'`);
	}
	return test.label.slice(0, prefixLength);
}
