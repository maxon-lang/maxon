// The tests of the user's VS Code cache, which the gate's tests run (tools/gate/suites/nodetool.maxtest). No download is real.
//
// Run with:  node --test scripts/vscodeCache.test.js

const assert = require('assert');
const { spawnSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { test } = require('node:test');
const { cacheDirectory, cached } = require('./vscodeCache');

const name = 'vscode-test-platform-1.0.0';
const completeFile = 'is-complete';

function emptyCache(t) {
	const cache = fs.mkdtempSync(path.join(os.tmpdir(), 'maxon-vscode-cache-'));
	t.after(() => fs.rmSync(cache, { recursive: true, force: true }));
	return cache;
}

// A download as the library makes one: the version's directory, its files, then the mark.
function writeCopy(into, holding) {
	const directory = path.join(into, name);
	fs.mkdirSync(directory);
	fs.writeFileSync(path.join(directory, 'code'), holding);
	fs.writeFileSync(path.join(directory, completeFile), '');
}

test('the cache is a directory of the user, chosen for each system', () => {
	assert.strictEqual(cacheDirectory('win32', { LOCALAPPDATA: 'C:\\Local' }, 'C:\\Users\\u'), 'C:\\Local\\maxon\\vscode-test');
	assert.strictEqual(cacheDirectory('win32', {}, 'C:\\Users\\u'), 'C:\\Users\\u\\AppData\\Local\\maxon\\vscode-test');
	assert.strictEqual(cacheDirectory('darwin', {}, '/Users/u'), '/Users/u/Library/Caches/maxon/vscode-test');
	assert.strictEqual(cacheDirectory('linux', {}, '/home/u'), '/home/u/.cache/maxon/vscode-test');
	assert.strictEqual(cacheDirectory('linux', { XDG_CACHE_HOME: '/var/cache/u' }, '/home/u'), '/var/cache/u/maxon/vscode-test');
	assert.strictEqual(cacheDirectory('linux', { XDG_CACHE_HOME: 'relative' }, '/home/u'), '/home/u/.cache/maxon/vscode-test');
});

test('the suite and the launcher finder both take VS Code from the cache, and name no directory of their own', () => {
	for (const user of ['vscode-cli.js', path.join('..', 'src', 'test', 'runTest.ts')]) {
		const source = fs.readFileSync(path.join(__dirname, user), 'utf8');
		assert.match(source, /vsCodeExecutable\(/, user);
		assert.match(source, /\/vscodeCache'/, user);
		assert.doesNotMatch(source, /cachePath|downloadAndUnzipVSCode|['"]\.vscode-test['"]/, user);
	}
});

test('a copy that the cache holds whole is not downloaded again', async t => {
	const cache = emptyCache(t);
	let downloads = 0;
	const download = async into => { downloads += 1; writeCopy(into, 'first'); };

	const directory = await cached(cache, name, download);
	assert.strictEqual(await cached(cache, name, download), directory);

	assert.strictEqual(downloads, 1);
	assert.deepStrictEqual(fs.readdirSync(cache), [name]);
});

test('two downloads at once leave one whole copy', async t => {
	const cache = emptyCache(t);
	let waiting = 0;
	let release;
	const both = new Promise(resolve => { release = resolve; });
	const download = holding => async into => {
		waiting += 1;
		if (waiting === 2) release();
		await both;
		writeCopy(into, holding);
	};

	const directories = await Promise.all([cached(cache, name, download('one')), cached(cache, name, download('two'))]);

	assert.strictEqual(directories[0], directories[1]);
	assert.ok(['one', 'two'].includes(fs.readFileSync(path.join(directories[0], 'code'), 'utf8')));
	assert.deepStrictEqual(fs.readdirSync(cache), [name]);
});

test('a download that fails part way leaves nothing', async t => {
	const cache = emptyCache(t);
	const download = async into => {
		fs.mkdirSync(path.join(into, name));
		throw new Error('the connection was cut');
	};

	await assert.rejects(cached(cache, name, download), /the connection was cut/);

	assert.deepStrictEqual(fs.readdirSync(cache), []);
});

test('a download that ends without the mark is not taken into the cache', async t => {
	const cache = emptyCache(t);

	await assert.rejects(cached(cache, name, async into => fs.mkdirSync(path.join(into, name))), /no whole copy/);

	assert.deepStrictEqual(fs.readdirSync(cache), []);
});

test('the directory of a download whose process has ended is removed by the next, and a running one\'s is kept', async t => {
	const cache = emptyCache(t);
	const ended = spawnSync(process.execPath, ['-e', '']).pid;
	const abandoned = `.download-${ended}-abandoned`;
	const running = `.download-${process.pid}-running`;
	fs.mkdirSync(path.join(cache, abandoned));
	fs.mkdirSync(path.join(cache, running));

	await cached(cache, name, async into => writeCopy(into, 'first'));

	assert.deepStrictEqual(fs.readdirSync(cache).sort(), [running, name]);
});
