import * as assert from 'assert';
import * as path from 'path';
import {
	ListedRoot,
	listsWholeRoot,
	parseTestListDocument,
	parseTestRunDocument,
	printedDocument,
	reportedPath,
	resultKey,
	TestResult,
	testFilterFor,
	testKey,
	undocumentedExit,
	verdictFor
} from '../../unitTestModel';

// The documents below are what `maxon test` printed for real runs, in a workspace folder of four
// projects, with that folder written for this host in place of WORKSPACE:
// - `bad/bad.maxproj` does not compile;
// - `one/` holds `calc/calc.maxtest` and, below a nested project file `sub/sub.maxproj` that is no project's,
//   `sub/inner.maxtest`;
// - `three/m/m.maxtest` does not parse;
// - `two/lib/lib.maxtest` holds a test that `#if` leaves out of every target.
const WORKSPACE = path.resolve('/workspace');
const ONE = path.join(WORKSPACE, 'one');
const CALC = path.join(ONE, 'calc', 'calc.maxtest');

function written(document: string, workspace: string): string {
	return document.split('WORKSPACE').join(JSON.stringify(workspace).slice(1, -1));
}

// `maxon test WORKSPACE --list --json`, run in WORKSPACE.
const WORKSPACE_LISTING = '{"root":"WORKSPACE","tests":[],"roots":['
	+ '{"root":"WORKSPACE/bad","refused":"error E3005: WORKSPACE/bad/bad.maxproj:6:2: Cannot return \'String\' from function declared to return \'ExitCode\'\\n'
	+ 'error: bad.maxproj could not be built — the reason is above\\n"},'
	+ '{"root":"WORKSPACE/one","tests":['
	+ '{"file":"one/calc/calc.maxtest","name":"doubles two","symbol":"__test_doubles_two","line":5,"select":"|0|"},'
	+ '{"file":"one/calc/calc.maxtest","name":"helper fails","symbol":"__test_helper_fails","line":9,"select":"|1|"},'
	+ '{"file":"one/calc/calc.maxtest","name":"another error is thrown","symbol":"__test_another_error_is_thrown","line":22,"select":"|2|"},'
	+ '{"file":"one/sub/inner.maxtest","name":"inner one","symbol":"__test_inner_one","line":1,"select":"|3|"}]},'
	+ '{"root":"WORKSPACE/three","refused":"error E2004: WORKSPACE/three/m/m.maxtest:2:29: Expected expression but got \'\\\\n\'\\n"},'
	+ '{"root":"WORKSPACE/two","tests":['
	+ '{"file":"two/lib/lib.maxtest","name":"two is two","symbol":"__test_two_is_two","line":1,"select":"|0|"},'
	+ '{"file":"two/lib/lib.maxtest","name":"no target builds this","symbol":"__test_no_target_builds_this","line":7,"leftOut":true}]}]}\n';

// `maxon test WORKSPACE/one/calc --list --json`, run in that directory, below its root.
const BELOW_ROOT_LISTING = '{"root":"WORKSPACE/one","tests":['
	+ '{"file":"calc.maxtest","name":"doubles two","symbol":"__test_doubles_two","line":5,"select":"|0|"},'
	+ '{"file":"calc.maxtest","name":"helper fails","symbol":"__test_helper_fails","line":9,"select":"|1|"}],'
	+ '"roots":[{"root":"WORKSPACE/one","tests":['
	+ '{"file":"calc.maxtest","name":"doubles two","symbol":"__test_doubles_two","line":5,"select":"|0|"},'
	+ '{"file":"calc.maxtest","name":"helper fails","symbol":"__test_helper_fails","line":9,"select":"|1|"}]}]}\n';

// `maxon test WORKSPACE/one --list --json` of an empty directory, which exits 1.
const EMPTY_LISTING = '{"root":"WORKSPACE","tests":[],"roots":[]}\n';

// `maxon test WORKSPACE/one --json`, run in that root. The helper's assertion is on line 2, and the test's
// call of the helper on line 11; `refuse()` throws on line 19 and is called on line 23.
const REPORT = '{"root":"WORKSPACE/one","total":4,"passed":2,"failed":2,"files":2,"compiled":true,"compileMs":69,"runMs":5,"results":['
	+ '{"file":"calc/calc.maxtest","name":"doubles two","symbol":"__test_doubles_two","line":5,"state":"passed","nanos":83},'
	+ '{"file":"calc/calc.maxtest","name":"helper fails","symbol":"__test_helper_fails","line":9,"state":"failed","nanos":1542,'
	+ '"failedAt":{"file":"calc/calc.maxtest","line":11},"output":"FAIL calc/calc.maxtest:2: Expect.equal\\n  expected: 5\\n  received: 4",'
	+ '"hashSeed":"3e2e450ae8ae45d4","hashTier":"aes"},'
	+ '{"file":"calc/calc.maxtest","name":"another error is thrown","symbol":"__test_another_error_is_thrown","line":22,"state":"failed","nanos":542,'
	+ '"threw":{"errorType":"Refusal","errorCase":"refused","file":"calc/calc.maxtest","line":23},"failedAt":{"file":"calc/calc.maxtest","line":23},'
	+ '"hashSeed":"3e2e450ae8ae45d4","hashTier":"aes"},'
	+ '{"file":"sub/inner.maxtest","name":"inner one","symbol":"__test_inner_one","line":1,"state":"passed","nanos":42}]}\n';

// `maxon test WORKSPACE/one --json --filter=nothing-matches`, which exits 1.
const NOTHING_RAN = '{"root":"WORKSPACE/one","reason":"no test matched \'nothing-matches\'","total":0,"passed":0,"failed":0,"files":0,'
	+ '"compiled":true,"compileMs":0,"runMs":0,"results":[]}\n';

function result(fields: Partial<TestResult>): TestResult {
	return { file: 'a.maxtest', name: 'a test', line: 1, state: 'passed', ...fields };
}

function listed(roots: ListedRoot[], root: string): ListedRoot {
	const found = roots.find(one => path.resolve(one.root) === root);
	assert.ok(found, `no root ${root} among ${roots.map(one => one.root).join(', ')}`);
	return found;
}

suite('parseTestListDocument', () => {
	test('reads each root of a workspace folder: the tests of each, and why the others were refused', () => {
		const roots = parseTestListDocument(written(WORKSPACE_LISTING, WORKSPACE), WORKSPACE);

		assert.deepStrictEqual(roots.map(one => [path.resolve(one.root), one.kind]), [
			[path.join(WORKSPACE, 'bad'), 'refused'],
			[ONE, 'listed'],
			[path.join(WORKSPACE, 'three'), 'refused'],
			[path.join(WORKSPACE, 'two'), 'listed']
		]);

		const bad = listed(roots, path.join(WORKSPACE, 'bad'));
		assert.match(bad.kind === 'refused' ? bad.problem : '', /^error E3005: .*bad\.maxproj could not be built/s);
		const three = listed(roots, path.join(WORKSPACE, 'three'));
		assert.match(three.kind === 'refused' ? three.problem : '', /^error E2004: .*m\.maxtest:2:29: Expected expression/);
	});

	test('a test is named by its absolute file, its name and its line, and the nested project\'s tests are the outer root\'s', () => {
		const one = listed(parseTestListDocument(written(WORKSPACE_LISTING, WORKSPACE), WORKSPACE), ONE);

		assert.deepStrictEqual(one.kind === 'listed' && one.tests, [
			{ file: CALC, name: 'doubles two', line: 5, leftOut: false, select: '|0|' },
			{ file: CALC, name: 'helper fails', line: 9, leftOut: false, select: '|1|' },
			{ file: CALC, name: 'another error is thrown', line: 22, leftOut: false, select: '|2|' },
			{ file: path.join(ONE, 'sub', 'inner.maxtest'), name: 'inner one', line: 1, leftOut: false, select: '|3|' }
		]);
	});

	test('marks the test #if leaves out', () => {
		const two = listed(parseTestListDocument(written(WORKSPACE_LISTING, WORKSPACE), WORKSPACE), path.join(WORKSPACE, 'two'));
		assert.deepStrictEqual(two.kind === 'listed' && two.tests.map(test => [test.name, test.leftOut]), [['two is two', false], ['no target builds this', true]]);
	});

	test('reads the paths of a listing made below its root as below the directory it was made in', () => {
		const roots = parseTestListDocument(written(BELOW_ROOT_LISTING, WORKSPACE), path.join(ONE, 'calc'));
		const one = listed(roots, ONE);
		assert.deepStrictEqual(one.kind === 'listed' && one.tests.map(test => test.file), [CALC, CALC]);
	});

	test('reads the listing of a directory that holds no test', () => {
		assert.deepStrictEqual(parseTestListDocument(written(EMPTY_LISTING, WORKSPACE), WORKSPACE), []);
	});

	test('refuses a listing without roots, or a root without an absolute path, its tests or why it was refused', () => {
		assert.throws(() => parseTestListDocument('{"root":"/w","tests":[]}', WORKSPACE), /"roots"/);
		assert.throws(() => parseTestListDocument('{"roots":[{"root":"one","tests":[]}]}', WORKSPACE), /absolute "root"/);
		const root = JSON.stringify(ONE);
		assert.throws(() => parseTestListDocument(`{"roots":[{"root":${root}}]}`, WORKSPACE), /neither its "tests" nor why/);
		assert.throws(() => parseTestListDocument(`{"roots":[{"root":${root},"tests":[],"refused":"x"}]}`, WORKSPACE), /neither its "tests" nor why/);
	});

	test('refuses a test that is neither selectable nor left out, or is both', () => {
		const rootOf = (test: string) => `{"roots":[{"root":${JSON.stringify(ONE)},"tests":[${test}]}]}`;
		assert.throws(() => parseTestListDocument(rootOf('{"file":"a.maxtest","name":"a","line":1}'), WORKSPACE), /neither selectable nor left out/);
		assert.throws(() => parseTestListDocument(rootOf('{"file":"a.maxtest","name":"a","line":1,"select":"|0|","leftOut":true}'), WORKSPACE), /neither selectable nor left out/);
		assert.throws(() => parseTestListDocument(rootOf('{"file":"a.maxtest","name":"a","select":"|0|"}'), WORKSPACE), /file, name and line/);
	});

	test('refuses text that is not the document', () => {
		assert.throws(() => parseTestListDocument('error E2001: a.maxtest:2:27: trailing whitespace; remove it', WORKSPACE));
	});
});

suite('listsWholeRoot', () => {
	test('a listing made at or above a root names all of its tests, and one made below it does not', () => {
		assert.strictEqual(listsWholeRoot(WORKSPACE, ONE), true);
		assert.strictEqual(listsWholeRoot(ONE, ONE), true);
		assert.strictEqual(listsWholeRoot(path.join(ONE, 'calc'), ONE), false);
		assert.strictEqual(listsWholeRoot(path.join(WORKSPACE, 'two'), ONE), false);
		assert.strictEqual(listsWholeRoot(ONE, path.join(WORKSPACE, '..one')), false);
	});
});

suite('reportedPath', () => {
	test('is the file below the root with forward slashes, as a run of the root reports it', () => {
		const report = parseTestRunDocument(written(REPORT, WORKSPACE));
		assert.strictEqual(reportedPath(CALC, ONE), report.results[0].file);
		assert.strictEqual(reportedPath(path.join(ONE, 'sub', 'inner.maxtest'), ONE), report.results[3].file);
	});
});

suite('parseTestRunDocument', () => {
	test('reads a real report, with the root it compiled the tests from', () => {
		const document = parseTestRunDocument(written(REPORT, WORKSPACE));

		assert.strictEqual(path.resolve(document.root), ONE);
		assert.strictEqual(document.reason, undefined);
		assert.deepStrictEqual(document.results.map(r => [r.file, r.name, r.state, r.failedAt?.line]), [
			['calc/calc.maxtest', 'doubles two', 'passed', undefined],
			['calc/calc.maxtest', 'helper fails', 'failed', 11],
			['calc/calc.maxtest', 'another error is thrown', 'failed', 23],
			['sub/inner.maxtest', 'inner one', 'passed', undefined]
		]);
	});

	test('reads the report of a run that ran nothing', () => {
		assert.strictEqual(parseTestRunDocument(written(NOTHING_RAN, WORKSPACE)).reason, "no test matched 'nothing-matches'");
	});

	test('refuses an unknown state', () => {
		assert.throws(() => parseTestRunDocument(`{"root":${JSON.stringify(ONE)},"results":[{"file":"a","name":"b","line":1,"state":"exploded"}]}`), /unknown state 'exploded'/);
	});

	test('refuses a note that is not text', () => {
		assert.throws(() => parseTestRunDocument(`{"root":${JSON.stringify(ONE)},"results":[{"file":"a","name":"b","line":1,"state":"failed","note":1}]}`), /"note"/);
	});

	test('refuses a document without results or without its root', () => {
		assert.throws(() => parseTestRunDocument(`{"root":${JSON.stringify(ONE)},"total":0}`), /"results"/);
		assert.throws(() => parseTestRunDocument('{"results":[]}'), /"root"/);
		assert.throws(() => parseTestRunDocument('compile failed'));
	});

	test('refuses a thrown error, or a failedAt, that does not say where', () => {
		const resultWith = (field: string) => `{"root":${JSON.stringify(ONE)},"results":[{"file":"a","name":"b","line":1,"state":"failed",${field}}]}`;
		assert.throws(() => parseTestRunDocument(resultWith('"threw":{"errorType":"E","errorCase":"c"}')), /thrown error/);
		assert.throws(() => parseTestRunDocument(resultWith('"failedAt":{"file":"a"}')), /"failedAt"/);
		assert.throws(() => parseTestRunDocument(resultWith('"failedAt":{"file":"a","line":0}')), /"failedAt"/);
	});
});

suite('printedDocument', () => {
	test('exit codes 0 and 1 print a document, and any other none', () => {
		assert.strictEqual(printedDocument(0), true);
		assert.strictEqual(printedDocument(1), true);
		assert.strictEqual(printedDocument(2), false);
		assert.strictEqual(printedDocument(null), false);
	});
});

suite('undocumentedExit', () => {
	test('the code that stands for a refused command line tells an old compiler\'s user to install the current one', () => {
		assert.match(undocumentedExit(2), /^exit code 2: .*older than this extension works with.*--exit-on-stdin-eof.*install the current Maxon/);
	});

	test('any other code is only named', () => {
		assert.strictEqual(undocumentedExit(3), 'exit code 3');
		assert.strictEqual(undocumentedExit(null), 'exit code null');
	});
});

suite('verdictFor', () => {
	const results = () => parseTestRunDocument(written(REPORT, WORKSPACE)).results;

	test('a pass carries its duration in milliseconds', () => {
		assert.deepStrictEqual(verdictFor(results()[0], ONE), { kind: 'passed', durationMs: 0.000083 });
		assert.deepStrictEqual(verdictFor(result({}), ONE), { kind: 'passed', durationMs: undefined });
	});

	test('a failure in a helper is located at the test\'s call of the helper, and says what the test printed', () => {
		assert.deepStrictEqual(verdictFor(results()[1], ONE), {
			kind: 'failed',
			message: 'FAIL calc/calc.maxtest:2: Expect.equal\n  expected: 5\n  received: 4',
			durationMs: 0.001542,
			location: { file: CALC, line: 10 }
		});
	});

	test('an uncaught error is named, and located at the call that raised it', () => {
		assert.deepStrictEqual(verdictFor(results()[2], ONE), {
			kind: 'failed',
			message: 'Threw Refusal.refused at calc/calc.maxtest:23',
			durationMs: 0.000542,
			location: { file: CALC, line: 22 }
		});
	});

	test('a failure without failedAt has no location of its own, so it is shown at the test', () => {
		const verdict = verdictFor(result({ state: 'failed', output: 'the program said this' }), ONE);
		assert.deepStrictEqual(verdict, { kind: 'failed', message: 'the program said this', durationMs: undefined, location: undefined });
	});

	test('the note of a result run alone is read, and said above what the test threw and printed', () => {
		const note = 'passed beside the other tests of its process, which then reported a memory leak; run alone to find the cause, it gave this result';
		const document = parseTestRunDocument(`{"root":${JSON.stringify(ONE)},"results":[{"file":"a","name":"b","line":1,"state":"failed","note":${JSON.stringify(note)},"output":"boom"}]}`);
		const verdict = verdictFor(document.results[0], ONE);
		assert.strictEqual(verdict.kind === 'passed' ? '' : verdict.message, `${note}\nboom`);
	});

	test('each state that is not a pass says what happened', () => {
		const expectations: [TestResult['state'], string, RegExp][] = [
			['failed', 'failed', /^Test failed$/],
			['crashed', 'failed', /^Crashed: /],
			['timedOut', 'failed', /^Timed out: /],
			['leaked', 'failed', /^Leaked: /],
			['didNotRun', 'errored', /^Did not run: /]
		];

		for (const [state, kind, message] of expectations) {
			const verdict = verdictFor(result({ state }), ONE);
			assert.strictEqual(verdict.kind, kind, state);
			assert.match(verdict.kind === 'passed' ? '' : verdict.message, message, state);
		}
	});
});

suite('matching results to listed tests', () => {
	test('a test listed from a workspace folder and reported by a run from its root share a key', () => {
		const one = listed(parseTestListDocument(written(WORKSPACE_LISTING, WORKSPACE), WORKSPACE), ONE);
		const report = parseTestRunDocument(written(REPORT, WORKSPACE));
		assert.ok(one.kind === 'listed');

		assert.deepStrictEqual(
			one.tests.map(test => testKey(test.file, test.name)),
			report.results.map(reported => resultKey(reported, ONE))
		);
	});

	test('the same name in another file is another test', () => {
		const reported = result({ file: 'tests/cli/help.maxtest', name: 'help lists commands' });
		assert.notStrictEqual(resultKey(reported, ONE), testKey(path.join(ONE, 'tests', 'cli', 'other.maxtest'), 'help lists commands'));
		assert.notStrictEqual(resultKey(reported, ONE), testKey(path.join(ONE, 'tests', 'cli', 'help.maxtest'), 'help lists'));
	});
});

suite('testFilterFor', () => {
	test('a whole root runs unfiltered', () => {
		assert.strictEqual(testFilterFor({ wholeFiles: [], testNames: ['x'] }, true), undefined);
	});

	test('whole files as a run of the root reports them, then single tests by name', () => {
		const filter = testFilterFor({ wholeFiles: [reportedPath(CALC, ONE)], testNames: ['adds, then subtracts'] }, false);
		assert.strictEqual(filter, 'calc/calc.maxtest,adds, then subtracts');
	});

	test('a partial run selecting nothing is refused', () => {
		assert.throws(() => testFilterFor({ wholeFiles: [], testNames: [] }, false));
	});
});
