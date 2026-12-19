import * as assert from 'assert';
import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import {
	CompilerLookup,
	CompilerSearch,
	compilerToRestartOn,
	isExecutableFile,
	locateCompiler,
	NoDebugAdapterMessage,
	noLanguageServerMessage
} from '../../compilerLocator';

const BINARY_NAME = 'maxon.exe';
const INSTALL_ROOT = path.join(path.sep, 'home', 'user', '.maxon');
const INSTALLED = path.join(INSTALL_ROOT, 'bin', BINARY_NAME);
const ON_PATH = path.join(path.sep, 'usr', 'local', 'bin', BINARY_NAME);
const CONFIGURED = path.join(path.sep, 'opt', 'chosen', BINARY_NAME);

interface World {
	executables: string[];
	onPath: string;
}

function searchIn(world: World, overrides: Partial<CompilerSearch>): CompilerSearch {
	return {
		configuredPath: '',
		installRoot: INSTALL_ROOT,
		binaryName: BINARY_NAME,
		findOnPath: async () => world.onPath,
		isExecutable: async (candidate: string) => world.executables.includes(candidate),
		...overrides
	};
}

function everywhereWorld(): World {
	return { executables: [CONFIGURED, ON_PATH, INSTALLED], onPath: ON_PATH };
}

suite('locateCompiler', () => {
	test('the setting beats PATH and the install directory', async () => {
		const found = await locateCompiler(searchIn(everywhereWorld(), { configuredPath: CONFIGURED }));

		assert.deepStrictEqual(found.choice, { executable: CONFIGURED, source: 'setting' });
		assert.deepStrictEqual(found.notices, []);
	});

	test('with no setting, PATH beats the install directory', async () => {
		const found = await locateCompiler(searchIn(everywhereWorld(), {}));

		assert.deepStrictEqual(found.choice, { executable: ON_PATH, source: 'path' });
		assert.deepStrictEqual(found.notices, []);
	});

	test('PATH is followed by the install directory', async () => {
		const world = everywhereWorld();
		world.onPath = '';

		const found = await locateCompiler(searchIn(world, {}));

		assert.deepStrictEqual(found.choice, { executable: INSTALLED, source: 'install' });
	});

	test('a setting that points at nothing is reported and the search goes on', async () => {
		const world = everywhereWorld();
		world.executables = [ON_PATH, INSTALLED];

		const found = await locateCompiler(searchIn(world, { configuredPath: CONFIGURED }));

		assert.deepStrictEqual(found.choice, { executable: ON_PATH, source: 'path' });
		assert.deepStrictEqual(found.notices, [{ kind: 'settingPointsAtNothing', configured: CONFIGURED }]);
	});

	test('nothing but the setting, PATH and the install directory is searched', async () => {
		const asked: string[] = [];
		const world: World = { executables: [], onPath: '' };

		const found = await locateCompiler(searchIn(world, {
			configuredPath: CONFIGURED,
			isExecutable: async (candidate: string) => {
				asked.push(candidate);
				return false;
			}
		}));

		assert.strictEqual(found.choice, undefined);
		assert.deepStrictEqual(asked, [CONFIGURED, INSTALLED]);
	});

	test('with no compiler anywhere nothing is chosen', async () => {
		const found = await locateCompiler(searchIn({ executables: [], onPath: '' }, {}));

		assert.strictEqual(found.choice, undefined);
	});
});

suite('compilerToRestartOn', () => {
	function lookupChoosing(executable: string | undefined): CompilerLookup {
		return { choice: executable === undefined ? undefined : { executable, source: 'path' }, notices: [] };
	}

	test('a compiler the search now finds replaces the compiler the server was started with', () => {
		assert.strictEqual(compilerToRestartOn(INSTALLED, lookupChoosing(ON_PATH)), ON_PATH);
	});

	test('the same compiler is kept', () => {
		assert.strictEqual(compilerToRestartOn(ON_PATH, lookupChoosing(ON_PATH)), ON_PATH);
	});

	test('a search that finds nothing keeps the compiler the server was started with', () => {
		assert.strictEqual(compilerToRestartOn(ON_PATH, lookupChoosing(undefined)), ON_PATH);
	});
});

suite('noLanguageServerMessage', () => {
	test('it names the compiler, says it is older than the extension works with or has no language server, and points at installing', () => {
		const message = noLanguageServerMessage(ON_PATH);

		assert.ok(message.includes(ON_PATH), message);
		assert.ok(message.includes('has no language server'), message);
		assert.ok(message.includes('Install'), message);
		assert.ok(message.includes('older than this extension works with'), message);
	});

	test('the debug adapter\'s message says the same without naming a language server', () => {
		assert.ok(NoDebugAdapterMessage.includes('debug adapter'), NoDebugAdapterMessage);
		assert.ok(NoDebugAdapterMessage.includes('older than this extension works with'), NoDebugAdapterMessage);
		assert.ok(NoDebugAdapterMessage.includes('Install'), NoDebugAdapterMessage);
	});
});

suite('isExecutableFile', () => {
	function inTemporaryDirectory(body: (directory: string) => Promise<void>): Promise<void> {
		const directory = fs.mkdtempSync(path.join(os.tmpdir(), 'maxon-compiler-locator-'));

		return body(directory).finally(() => fs.rmSync(directory, { recursive: true, force: true }));
	}

	test('a path that does not exist is not executable', () => inTemporaryDirectory(async directory => {
		assert.strictEqual(await isExecutableFile(path.join(directory, 'absent')), false);
	}));

	test('a directory is not executable, whatever its permissions say', () => inTemporaryDirectory(async directory => {
		assert.strictEqual(await isExecutableFile(directory), false);
	}));

	test('a file made executable is executable', () => inTemporaryDirectory(async directory => {
		const compiler = path.join(directory, 'maxon');
		fs.writeFileSync(compiler, '');
		fs.chmodSync(compiler, 0o755);

		assert.strictEqual(await isExecutableFile(compiler), true);
	}));

	test('a file without the executable bit is not, on a host that has one', function () {
		if (os.platform() === 'win32') {
			this.skip();
		}

		return inTemporaryDirectory(async directory => {
			const data = path.join(directory, 'maxon');
			fs.writeFileSync(data, '');
			fs.chmodSync(data, 0o644);

			assert.strictEqual(await isExecutableFile(data), false);
		});
	});
});
