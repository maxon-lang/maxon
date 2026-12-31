import * as assert from 'assert';
import * as fs from 'fs';
import * as path from 'path';
import * as vscode from 'vscode';
import type { SpecTestController } from '../../specTestController';
import type { UnitTestController } from '../../testController';
import { pathKey } from '../../unitTestModel';
import { activateMaxonExtension, FixtureProjectFileName, stageProject } from './fixtures';

/**
 * The Test Explorer and the spec suite, driven through their run profiles against the compiler under
 * test. Every list comes from `--list --json`, and every verdict from `--json` or the `--save-results` file.
 */

interface MaxonExtensionApi {
    getUnitTests(): UnitTestController | undefined;
    getSpecTests(): SpecTestController | undefined;
}

type RecordedOutcome = 'passed' | 'failed' | 'errored' | 'skipped';

interface RecordedResult {
    state: RecordedOutcome;
    message: string;
    location: vscode.Location | undefined;
}

interface RecordedRun {
    outcomes: Map<string, RecordedResult>;
    commands: string[];
}

const RecordedOutcomes: ReadonlySet<string> = new Set<RecordedOutcome>(['passed', 'failed', 'errored', 'skipped']);
const CommandEchoPrefix = '> ';

// A scan lists each workspace folder, the checkout among them, through the compiler.
const DiscoveryDeadlineMs = 300000;
const RunDeadlineMs = 120000;
const PollMs = 250;

const PassingTestName = 'doubling two gives four';
const FailingTestName = 'doubling two gives five';
const LeftOutTestName = 'no target builds this';
const HiddenTestName = 'beneath a marker below the root';
const NestedTestName = 'a test below a nested project file';
const FailingHelperCall = '\ttry expectDouble(2, expected: 5)';

const CalcSource = [
    'export function double(value Count) returns Count',
    '\treturn try value * 2 otherwise panic("doubling overflowed")',
    "end 'double'",
    ''
].join('\n');

// The left-out test is in a branch no target builds, which only the compiler's parse can tell. The
// failing test fails in its helper's assertion, which the report locates at the test's call of the helper.
const CalcTestSource = [
    'function expectDouble(value Count, expected Count) throws TestFailure',
    '\ttry Expect.equal(double(value), expected: expected)',
    "end 'expectDouble'",
    '',
    `test '${PassingTestName}'`,
    '\tExpect.equal(double(2), expected: 4)',
    `end '${PassingTestName}'`,
    '',
    '#if os(Windows)',
    '\t#if not os(Windows)',
    `\t\ttest '${LeftOutTestName}'`,
    '\t\t\tExpect.equal(double(2), expected: 0)',
    `\t\tend '${LeftOutTestName}'`,
    '\t#endif',
    '#endif',
    '',
    `test '${FailingTestName}'`,
    '\ttry expectDouble(2, expected: 4)',
    FailingHelperCall,
    `end '${FailingTestName}'`,
    ''
].join('\n');

function passingTestSource(name: string): string {
    return [`test '${name}'`, '\tExpect.equal(1, expected: 1)', `end '${name}'`, ''].join('\n');
}

const LibSource = [
    'export function one() returns Count',
    '\treturn 1',
    "end 'one'",
    ''
].join('\n');

// A project file whose code does not compile, so the compiler refuses to list its tests.
const RefusedProjectSource = [
    'export function app() returns ExitCode',
    '\tBuild.build(".")',
    '\treturn "not an exit code"',
    "end 'app'",
    ''
].join('\n');

function lineOf(source: string, text: string): number {
    const line = source.split('\n').indexOf(text);
    assert.ok(line >= 0, `the fixture holds no line '${text}'`);
    return line;
}

function recordRuns(controller: vscode.TestController, runs: RecordedRun[]): vscode.Disposable {
    const original = controller.createTestRun;

    controller.createTestRun = (request, name, persist) => {
        const run = original.call(controller, request, name, persist);
        const recorded: RecordedRun = { outcomes: new Map(), commands: [] };
        runs.push(recorded);

        return new Proxy(run, {
            get(target, property, receiver) {
                const value = Reflect.get(target, property, receiver);
                if (typeof value !== 'function') return value;

                if (property === 'appendOutput') {
                    return (output: string, ...rest: unknown[]) => {
                        if (output.startsWith(CommandEchoPrefix)) recorded.commands.push(output.slice(CommandEchoPrefix.length).trim());
                        return value.call(target, output, ...rest);
                    };
                }

                if (typeof property !== 'string' || !RecordedOutcomes.has(property)) return value.bind(target);

                return (item: vscode.TestItem, ...rest: unknown[]) => {
                    const message = rest[0] instanceof vscode.TestMessage ? rest[0] : undefined;
                    recorded.outcomes.set(item.id, { state: property as RecordedOutcome, message: String(message?.message ?? ''), location: message?.location });
                    return value.call(target, item, ...rest);
                };
            }
        });
    };

    return new vscode.Disposable(() => { controller.createTestRun = original; });
}

function topLevelItem(controller: vscode.TestController, matches: (item: vscode.TestItem) => boolean): vscode.TestItem | undefined {
    let found: vscode.TestItem | undefined;
    controller.items.forEach(item => {
        if (matches(item)) found = item;
    });
    return found;
}

function children(item: vscode.TestItem): vscode.TestItem[] {
    const out: vscode.TestItem[] = [];
    item.children.forEach(child => out.push(child));
    return out;
}

function childNamed(item: vscode.TestItem, label: string): vscode.TestItem {
    const found = children(item).find(child => child.label === label);
    assert.ok(found, `${item.label} has no item '${label}': ${children(item).map(child => child.label).join(', ')}`);
    return found;
}

function isAt(item: vscode.TestItem, fsPath: string): boolean {
    return item.uri !== undefined && pathKey(item.uri.fsPath) === pathKey(fsPath);
}

function rootItemOf(controller: vscode.TestController, root: string): vscode.TestItem | undefined {
    return topLevelItem(controller, item => isAt(item, root));
}

function shownRoot(controller: vscode.TestController, root: string): vscode.TestItem {
    const item = rootItemOf(controller, root);
    assert.ok(item, `the Test Explorer shows no root ${root}`);
    return item;
}

function fileItemIn(rootItem: vscode.TestItem, file: string): vscode.TestItem {
    const found = children(rootItem).find(child => isAt(child, file));
    assert.ok(found, `the root ${rootItem.label} shows no file ${file}: ${children(rootItem).map(child => child.label).join(', ')}`);
    return found;
}

async function runOnce(controller: vscode.TestController, profile: vscode.TestRunProfile, include: vscode.TestItem[]): Promise<RecordedRun> {
    const runs: RecordedRun[] = [];
    const recording = recordRuns(controller, runs);
    try {
        await profile.runHandler(new vscode.TestRunRequest(include, undefined, profile), new vscode.CancellationTokenSource().token);
    } finally {
        recording.dispose();
    }

    assert.strictEqual(runs.length, 1, `expected one run, and ${runs.length} were created`);
    return runs[0];
}

/** The arguments a run passed, after the compiler's path: the echo is `<compiler> <arguments>`. */
function argumentsOf(command: string, compiler: string): string {
    assert.ok(command.startsWith(`${compiler} `), `the run echoed '${command}', which does not start with the session's compiler ${compiler}`);
    return command.slice(compiler.length + 1);
}

/**
 * The command was `maxon test <root> --json<rest>`. The root is spelled as the compiler's listing
 * spelled it, which is compared to the staged directory as a path, not as text.
 */
function assertCommandFromRoot(run: RecordedRun, command: string, compiler: string, root: string, rest: string): void {
    const args = argumentsOf(command, compiler);
    const head = 'test ';
    const tail = ` --json${rest}`;
    assert.ok(args.startsWith(head) && args.endsWith(tail), `the run was not 'test <root>${tail}': ${describe(run)}`);
    assert.strictEqual(pathKey(args.slice(head.length, args.length - tail.length)), pathKey(root), `the run was not made from the root: ${describe(run)}`);
}

/** The run's one command was `maxon test <root> --json<rest>`. */
function assertRanFromRoot(run: RecordedRun, compiler: string, root: string, rest: string): void {
    assert.strictEqual(run.commands.length, 1, describe(run));
    assertCommandFromRoot(run, run.commands[0], compiler, root, rest);
}

function describe(run: RecordedRun): string {
    return `${JSON.stringify([...run.outcomes].map(([id, outcome]) => [id, outcome.state, outcome.message]))} after ${JSON.stringify(run.commands)}`;
}

suite('Test Explorer through the compiler', () => {
    let unitTests: UnitTestController;
    let compiler: string;

    suiteSetup(async function () {
        this.timeout(DiscoveryDeadlineMs);

        const ext = await activateMaxonExtension();
        const api = ext.exports as MaxonExtensionApi;
        const registered = api.getUnitTests();
        assert.ok(registered, 'the extension registered no Test Explorer');
        unitTests = registered;

        const exported = ext.exports as { getClient(): { sendRequest<R>(method: string): Promise<R>; } | undefined; };
        const client = exported.getClient();
        assert.ok(client, 'the extension activated without a language client');
        const answer = await client.sendRequest<{ path: string; }>('maxon/compiler');
        compiler = answer.path;
    });

    test('a project with a nested project directory is one root, listed and run from the outer project\'s root', async function () {
        this.timeout(DiscoveryDeadlineMs + 3 * RunDeadlineMs);
        const { controller, runProfile } = unitTests;

        const root = stageProject('test-explorer-root', {
            'calc/calc.maxon': CalcSource,
            'calc/calc.maxtest': CalcTestSource,
            'calc/fixtures/.maxonignore': '',
            'calc/fixtures/hidden.maxtest': passingTestSource(HiddenTestName),
            [`sub/${FixtureProjectFileName}`]: '',
            'sub/sub.maxon': LibSource,
            'sub/sub.maxtest': passingTestSource(NestedTestName)
        });
        const testFile = path.join(root, 'calc', 'calc.maxtest');

        await unitTests.discover();

        const rootItem = shownRoot(controller, root);
        assert.strictEqual(rootItem.error, undefined);
        assert.strictEqual(rootItemOf(controller, path.join(root, 'sub')), undefined, 'the nested project directory is shown as a root of its own');
        assert.deepStrictEqual(children(rootItem).map(child => child.label).sort(), ['calc/calc.maxtest', 'sub/sub.maxtest'],
            'the root shows its files of tests, the nested directory\'s among them and none beneath a .maxonignore below it');

        const fileItem = fileItemIn(rootItem, testFile);
        assert.deepStrictEqual(children(fileItem).map(child => child.label).sort(), [FailingTestName, PassingTestName].sort(),
            'the Test Explorer lists exactly the tests the compiler builds for this target');
        assert.strictEqual(childNamed(fileItem, PassingTestName).range?.start.line, lineOf(CalcTestSource, `test '${PassingTestName}'`));
        assert.strictEqual(childNamed(fileItem, FailingTestName).range?.start.line, lineOf(CalcTestSource, `test '${FailingTestName}'`));

        const single = await runOnce(controller, runProfile, [childNamed(fileItem, PassingTestName)]);
        assertRanFromRoot(single, compiler, root, ` --filter=${PassingTestName}`);
        assert.strictEqual(single.outcomes.get(childNamed(fileItem, PassingTestName).id)?.state, 'passed', describe(single));

        const file = await runOnce(controller, runProfile, [fileItem]);
        assertRanFromRoot(file, compiler, root, ' --filter=calc/calc.maxtest');
        assert.strictEqual(file.outcomes.get(childNamed(fileItem, PassingTestName).id)?.state, 'passed', describe(file));

        const whole = await runOnce(controller, runProfile, [rootItem]);
        assertRanFromRoot(whole, compiler, root, '');
        const nested = childNamed(fileItemIn(rootItem, path.join(root, 'sub', 'sub.maxtest')), NestedTestName);
        assert.strictEqual(whole.outcomes.get(nested.id)?.state, 'passed', describe(whole));
    });

    test('a failure in a helper is shown at the test\'s call of the helper', async function () {
        this.timeout(DiscoveryDeadlineMs + RunDeadlineMs);
        const { controller, runProfile } = unitTests;

        const root = stageProject('test-explorer-failed-at', { 'calc/calc.maxon': CalcSource, 'calc/calc.maxtest': CalcTestSource });
        const testFile = path.join(root, 'calc', 'calc.maxtest');
        await unitTests.discover();

        const failing = childNamed(fileItemIn(shownRoot(controller, root), testFile), FailingTestName);
        const run = await runOnce(controller, runProfile, [failing]);

        const failed = run.outcomes.get(failing.id);
        assert.strictEqual(failed?.state, 'failed', describe(run));
        assert.match(failed.message, /expected: 5/, 'the failure does not carry what the test printed');
        assert.ok(failed.location, `the failure has no location: ${describe(run)}`);
        assert.strictEqual(pathKey(failed.location.uri.fsPath), pathKey(testFile));
        assert.strictEqual(failed.location.range.start.line, lineOf(CalcTestSource, FailingHelperCall),
            'the failure is not shown at the test\'s call of the helper whose assertion failed');
    });

    test('two projects of one workspace folder are two roots, each run from its own', async function () {
        this.timeout(DiscoveryDeadlineMs + RunDeadlineMs);
        const { controller, runProfile } = unitTests;

        const roots = ['test-explorer-two-roots-a', 'test-explorer-two-roots-b'].map(name =>
            stageProject(name, { 'lib/lib.maxon': LibSource, 'lib/lib.maxtest': passingTestSource(`${name} passes`) }));
        await unitTests.discover();

        const rootItems = roots.map(root => shownRoot(controller, root));
        const run = await runOnce(controller, runProfile, rootItems);

        assert.strictEqual(run.commands.length, 2, describe(run));
        roots.forEach((root, i) => {
            const command = run.commands.find(one => argumentsOf(one, compiler).includes(path.basename(root)));
            assert.ok(command, `no run was made from ${root}: ${describe(run)}`);
            assertCommandFromRoot(run, command, compiler, root, '');

            const test = children(children(rootItems[i])[0])[0];
            assert.strictEqual(run.outcomes.get(test.id)?.state, 'passed', describe(run));
        });
    });

    test('a root the compiler refuses to list shows its refusal on the root\'s node', async function () {
        this.timeout(DiscoveryDeadlineMs + RunDeadlineMs);
        const { controller, runProfile } = unitTests;

        const root = stageProject('test-explorer-refused', {
            [FixtureProjectFileName]: RefusedProjectSource,
            'lib/lib.maxon': LibSource,
            'lib/lib.maxtest': passingTestSource('never listed')
        });
        await unitTests.discover();

        const rootItem = shownRoot(controller, root);
        assert.match(String(rootItem.error ?? ''), /E3005/, `the refused root's node does not show the compiler's refusal: ${rootItem.error}`);
        assert.strictEqual(rootItem.children.size, 0);

        const run = await runOnce(controller, runProfile, [rootItem]);
        assert.deepStrictEqual(run.commands, [], 'a run of a refused root ran the compiler');
    });
});

suite('Spec suite through the compiler', () => {
    const SpecFile = 'bool-type.md';
    const SpecTests = ['basic-bool', 'bool-parameter', 'bool-from-comparison'];
    const SpecFeature = 'bool-type';
    // A spec file whose feature is not its file name.
    const NamedFeatureSpecFile = 'ranged-typealias.md';
    const NamedFeature = 'Ranged Typealias';

    let specTests: SpecTestController;
    let development: string;

    suiteSetup(async function () {
        this.timeout(DiscoveryDeadlineMs);

        const ext = await activateMaxonExtension();
        const api = ext.exports as MaxonExtensionApi & { getClient(): { sendRequest<R>(method: string): Promise<R>; } | undefined; };

        const client = api.getClient();
        assert.ok(client, 'the extension activated without a language client');
        development = (await client.sendRequest<{ development: string; }>('maxon/compiler')).development;

        const started = Date.now();
        let registered = api.getSpecTests();
        while (!registered && Date.now() - started < DiscoveryDeadlineMs) {
            await new Promise(resolve => setTimeout(resolve, PollMs));
            registered = api.getSpecTests();
        }
        assert.ok(registered, 'the spec suite was not registered for the checkout the session names');
        specTests = registered;
        await specTests.discover();
    });

    function specFileItem(file = SpecFile): vscode.TestItem {
        const item = topLevelItem(specTests.controller, one => one.id === file);
        assert.ok(item, `the spec suite did not list ${file}`);
        return item;
    }

    test('a spec file is listed with its feature, and its tests at their markers', () => {
        const item = specFileItem();
        assert.strictEqual(item.description, SpecFeature);
        assert.strictEqual(specFileItem(NamedFeatureSpecFile).description, NamedFeature, 'the description is not the feature its front matter names');
        assert.deepStrictEqual(children(item).map(child => child.label).sort(), [...SpecTests].sort());

        for (const child of children(item)) {
            assert.ok(child.range && child.uri, `${child.id} has no location`);
            const marker = fs.readFileSync(child.uri.fsPath, 'utf8').split(/\r?\n/)[child.range.start.line];
            assert.ok(marker.includes(child.label), `${child.id} points at '${marker}', not its marker`);
        }
    });

    test('a whole spec file runs as the filter of its labels, and each result is read from the saved results', async function () {
        this.timeout(RunDeadlineMs);

        const item = specFileItem();
        const run = await runOnce(specTests.controller, specTests.runProfile, [item]);

        assert.strictEqual(run.commands.length, 1, describe(run));
        const args = argumentsOf(run.commands[0], development);
        assert.match(args, /^spec-test --filter=bool-type\/ --save-results=.+$/, `the run was not filtered to ${SpecFile}: ${describe(run)}`);

        for (const child of children(item)) {
            assert.strictEqual(run.outcomes.get(child.id)?.state, 'passed', `${child.id}: ${describe(run)}`);
        }
    });

    test('a single spec test runs as the filter of its label', async function () {
        this.timeout(RunDeadlineMs);

        const test = childNamed(specFileItem(), SpecTests[0]);
        const run = await runOnce(specTests.controller, specTests.runProfile, [test]);

        assert.match(argumentsOf(run.commands[0], development), /^spec-test --filter=bool-type\/basic-bool --save-results=.+$/, describe(run));
        assert.deepStrictEqual([...run.outcomes.keys()], [test.id], describe(run));
        assert.strictEqual(run.outcomes.get(test.id)?.state, 'passed', describe(run));
    });
});
