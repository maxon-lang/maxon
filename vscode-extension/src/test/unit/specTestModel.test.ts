import * as assert from 'assert';
import * as path from 'path';
import { parseSpecListDocument, parseSpecResults, specFilters } from '../../specTestModel';

const ROOT = path.resolve('/checkout', 'specs');

// What `maxon spec-test --only=bool-type.md --only=ranged-typealias.md --only=inline-allocation-under-preemption.md
// --only=register-spill.md --list --json` printed for some of its tests, with the root written for this host. A file whose front
// matter names no feature (register-spill.md) lists its tests with none.
const LISTING = `{"root":${JSON.stringify(ROOT)},"tests":[`
	+ '{"file":"bool-type.md","name":"basic-bool","line":46,"key":"bool-type.md: basic-bool","label":"bool-type/basic-bool","feature":"bool-type"},'
	+ '{"file":"bool-type.md","name":"bool-parameter","line":62,"key":"bool-type.md: bool-parameter","label":"bool-type/bool-parameter","feature":"bool-type"},'
	+ '{"file":"ranged-typealias.md","name":"basic-declaration","line":127,"key":"ranged-typealias.md: basic-declaration","label":"ranged-typealias/basic-declaration",'
	+ '"feature":"Ranged Typealias"},'
	+ '{"file":"inline-allocation-under-preemption.md","name":"eight-services-churning-constant-capacity-arrays-keep-their-sums","line":19,'
	+ '"key":"inline-allocation-under-preemption.md: eight-services-churning-constant-capacity-arrays-keep-their-sums",'
	+ '"label":"inline-allocation-under-preemption/eight-services-churning-constant-capacity-arrays-keep-their-sums",'
	+ '"feature":"inline-allocation-under-preemption","leftOut":"run by hand"},'
	+ '{"file":"register-spill.md","name":"idle-across-loop","line":207,"key":"register-spill.md: idle-across-loop","label":"register-spill/idle-across-loop"}]}\n';

// What `--save-results=` wrote for a run of `--filter=abs/abs.float --filter=abs/abs.zero`.
const SAVED = 'minimaxon-spec-results 1\nP\tabs.md: abs.float\t\nP\tabs.md: abs.zero\t\nend 2\n';

suite('parseSpecListDocument', () => {
	test('reads the spec directory and each test, with its feature and the reason a run leaves one out', () => {
		const listing = parseSpecListDocument(LISTING);

		assert.strictEqual(listing.root, ROOT);
		assert.deepStrictEqual(listing.tests.map(test => [test.file, test.name, test.line, test.key, test.label, test.feature, test.leftOut]), [
			['bool-type.md', 'basic-bool', 46, 'bool-type.md: basic-bool', 'bool-type/basic-bool', 'bool-type', undefined],
			['bool-type.md', 'bool-parameter', 62, 'bool-type.md: bool-parameter', 'bool-type/bool-parameter', 'bool-type', undefined],
			['ranged-typealias.md', 'basic-declaration', 127, 'ranged-typealias.md: basic-declaration', 'ranged-typealias/basic-declaration',
				'Ranged Typealias', undefined],
			['inline-allocation-under-preemption.md', 'eight-services-churning-constant-capacity-arrays-keep-their-sums', 19,
				'inline-allocation-under-preemption.md: eight-services-churning-constant-capacity-arrays-keep-their-sums',
				'inline-allocation-under-preemption/eight-services-churning-constant-capacity-arrays-keep-their-sums',
				'inline-allocation-under-preemption', 'run by hand'],
			['register-spill.md', 'idle-across-loop', 207, 'register-spill.md: idle-across-loop', 'register-spill/idle-across-loop', undefined, undefined]
		]);
	});

	test('refuses a feature that is not text', () => {
		const listing = `{"root":${JSON.stringify(ROOT)},"tests":[{"file":"a.md","name":"t","line":1,"key":"a.md: t","label":"a/t","feature":3}]}`;
		assert.throws(() => parseSpecListDocument(listing), /"feature" is not text/);
	});

	test('refuses a listing without an absolute root', () => {
		assert.throws(() => parseSpecListDocument('{"tests":[]}'), /"root"/);
		assert.throws(() => parseSpecListDocument('{"root":"specs","tests":[]}'), /absolute "root"/);
	});

	test('refuses a test without the key its result is saved under', () => {
		const listing = `{"root":${JSON.stringify(ROOT)},"tests":[{"file":"a.md","name":"t","line":1,"label":"a/t"}]}`;
		assert.throws(() => parseSpecListDocument(listing), /key and label/);
	});

	test('refuses the text of a listing', () => {
		assert.throws(() => parseSpecListDocument('bool-type.md:\n  basic-bool\n\n 1 test across 1 file.'));
	});
});

suite('parseSpecResults', () => {
	test('reads each saved result by its key', () => {
		assert.deepStrictEqual(parseSpecResults(SAVED, 'results.txt'), [
			{ key: 'abs.md: abs.float', outcome: 'passed', detail: '' },
			{ key: 'abs.md: abs.zero', outcome: 'passed', detail: '' }
		]);
	});

	test('reads every outcome, and a failure\'s escaped reason', () => {
		const saved = 'minimaxon-spec-results 1\n'
			+ 'F\ta.md: fails\texpected 1\\n  got 2\\t\\\\done\\r\n'
			+ 'U\ta.md: unsupported\t\n'
			+ 'M\ta.md: by hand\t\n'
			+ 'end 3\n';

		assert.deepStrictEqual(parseSpecResults(saved, 'results.txt'), [
			{ key: 'a.md: fails', outcome: 'failed', detail: 'expected 1\n  got 2\t\\done\r' },
			{ key: 'a.md: unsupported', outcome: 'skipped', detail: '' },
			{ key: 'a.md: by hand', outcome: 'manual', detail: '' }
		]);
	});

	test('reads a run that saved no result', () => {
		assert.deepStrictEqual(parseSpecResults('minimaxon-spec-results 1\nend 0\n', 'results.txt'), []);
	});

	test('refuses a file a run did not finish', () => {
		assert.throws(() => parseSpecResults('minimaxon-spec-results 1\nP\tabs.md: abs.float\t\n', 'results.txt'), /did not end/);
		assert.throws(() => parseSpecResults('minimaxon-spec-results 1\nP\tabs.md: abs.float\t\nend 2\n', 'results.txt'), /did not end/);
		assert.throws(() => parseSpecResults('minimaxon-spec-results 1\nend 0', 'results.txt'), /not a file of results/);
		assert.throws(() => parseSpecResults('', 'results.txt'), /not a file of results/);
	});

	test('refuses a row that is not written as results are', () => {
		const frame = (row: string) => `minimaxon-spec-results 1\n${row}\nend 1\n`;

		assert.throws(() => parseSpecResults(frame('P\tabs.md: abs.float'), 'results.txt'), /2 fields, not 3/);
		assert.throws(() => parseSpecResults(frame('X\tabs.md: abs.float\t'), 'results.txt'), /tag X/);
		assert.throws(() => parseSpecResults(frame('F\tabs.md: abs.float\tbad \\q escape'), 'results.txt'), /not written as results are/);
		assert.throws(() => parseSpecResults(frame('P\tabs.float\t'), 'results.txt'), /names no spec file and test/);
		assert.throws(() => parseSpecResults(frame('P\tabs.md: \t'), 'results.txt'), /names no spec file and test/);
	});
});

suite('specFilters', () => {
	const tests = parseSpecListDocument(LISTING).tests;

	test('the whole suite runs unfiltered', () => {
		assert.deepStrictEqual(specFilters([{ whole: true, tests }], true), []);
	});

	test('a whole spec file is the part of its labels before the test, and a single test its label', () => {
		assert.deepStrictEqual(specFilters([
			{ whole: true, tests: tests.slice(0, 2) },
			{ whole: false, tests: tests.slice(2, 3) }
		], false), ['bool-type/', 'ranged-typealias/basic-declaration']);
	});

	test('a label that does not end in its test\'s name is refused', () => {
		const odd = { ...tests[0], label: 'bool-type/other' };
		assert.throws(() => specFilters([{ whole: true, tests: [odd] }], false), /does not end in its test's name/);
	});

	test('a spec file selected with no test is refused', () => {
		assert.throws(() => specFilters([{ whole: false, tests: [] }], false), /no test/);
	});
});
