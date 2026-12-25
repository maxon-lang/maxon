// The tests of the user's VS Code cache, which the gate's tests run (tools/gate/suites/nodetool.maxtest). No download is real.
//
// Run with:  node --test scripts/vscodeCache.test.js

const assert = require('assert');
const { spawnSync } = require('child_process');
const fs = require('fs');
const os = require('os');
const path = require('path');
const { test } = require('node:test');
const { cacheDirectory, cached, downloadPlatform, httpGet, refusalOf, resolveVsCode, vsCodeExecutable } = require('./vscodeCache');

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

test('each machine takes the VS Code that the library names for it', () => {
	for (const [system, arch, name] of [
		['win32', 'x64', 'win32-x64-archive'],
		['win32', 'arm64', 'win32-arm64-archive'],
		['darwin', 'x64', 'darwin'],
		['darwin', 'arm64', 'darwin-arm64'],
		['linux', 'x64', 'linux-x64'],
		['linux', 'arm64', 'linux-arm64'],
		['linux', 'arm', 'linux-armhf'],
	]) {
		assert.strictEqual(downloadPlatform(system, arch), name);
	}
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

const platform = 'win32-x64-archive';
const releasesUrl = 'https://update.code.visualstudio.com/api/releases/stable?released=true';
const downloadUrl = version => `https://update.code.visualstudio.com/${version}/${platform}/stable?released=true`;
const archiveUrl = 'https://vscode.download.prss.microsoft.com/archive.zip';
const archiveHost = 'vscode.download.prss.microsoft.com';
const releases = (...versions) => ({ statusCode: 200, headers: {}, body: JSON.stringify(versions) });
const redirect = { statusCode: 302, headers: { location: archiveUrl } };
const served = { statusCode: 200, headers: {} };
const refused = { error: 'connect ECONNREFUSED' };

// The answers of the three questions; `asked` collects the addresses.
function answers({ api = releases('1.151.1', '1.150.0'), update = redirect, archive = served } = {}, asked = []) {
	return async url => {
		asked.push(url);
		if (url === releasesUrl) return api;
		return new URL(url).host === archiveHost ? archive : update;
	};
}

function extensionTaking(t, range = '^1.107.0') {
	const directory = emptyCache(t);
	fs.writeFileSync(path.join(directory, 'package.json'), JSON.stringify({ engines: { vscode: range } }));
	return directory;
}

function hold(cache, version, { complete = true, of = platform } = {}) {
	const directory = path.join(cache, `vscode-${of}-${version}`);
	fs.mkdirSync(directory, { recursive: true });
	if (complete) fs.writeFileSync(path.join(directory, completeFile), '');
}

// A cache holding the versions, and what is resolved in it for an extension taking `range`.
async function resolved(t, { cachedVersions = [], range, ...world } = {}, asked = []) {
	const cache = emptyCache(t);
	for (const version of cachedVersions) hold(cache, version);
	return resolveVsCode(extensionTaking(t, range), { cache, platform, request: answers(world, asked) });
}

test('the wanted version that the cache holds whole is used, and no download is asked after', async t => {
	const asked = [];

	const found = await resolved(t, { cachedVersions: ['1.151.1'], update: refused, archive: refused }, asked);

	assert.deepStrictEqual(found, { kind: 'cached', version: '1.151.1' });
	assert.deepStrictEqual(asked, [releasesUrl]);
});

test('the wanted version is downloaded where the update host and the host it names answer', async t => {
	const asked = [];

	const found = await resolved(t, { cachedVersions: ['1.150.0'] }, asked);

	assert.deepStrictEqual(found, { kind: 'download', version: '1.151.1' });
	assert.deepStrictEqual(asked, [releasesUrl, downloadUrl('1.151.1'), archiveUrl]);
});

test('a download host that refuses leaves the newest whole cached copy', async t => {
	for (const [world, host] of [[{ update: refused }, 'update.code.visualstudio.com'], [{ archive: refused }, archiveHost]]) {
		const found = await resolved(t, { cachedVersions: ['1.149.0', '1.150.0'], ...world });

		assert.deepStrictEqual(found, { kind: 'cached', version: '1.150.0', cause: `${host}: connect ECONNREFUSED` });
	}
});

test('a download that cannot be had, with nothing cached, says why', async t => {
	const found = await resolved(t, { archive: refused });

	assert.deepStrictEqual(found, { kind: 'unavailable', cause: `${archiveHost}: connect ECONNREFUSED` });
});

test('a version API that cannot be reached leaves the cached copy, else says why', async t => {
	const cause = 'update.code.visualstudio.com: connect ECONNREFUSED';

	assert.deepStrictEqual(await resolved(t, { cachedVersions: ['1.150.0'], api: refused }), { kind: 'cached', version: '1.150.0', cause });
	assert.deepStrictEqual(await resolved(t, { api: refused }), { kind: 'unavailable', cause });
});

test('an incomplete copy, one that engines.vscode refuses and another platform\'s are passed over', async t => {
	const cache = emptyCache(t);
	hold(cache, '1.150.0', { complete: false });
	hold(cache, '1.100.0');
	hold(cache, '2.0.0');
	hold(cache, '1.149.0', { of: 'darwin' });
	const extension = extensionTaking(t);
	const options = { cache, platform, request: answers({ api: refused }) };

	assert.strictEqual((await resolveVsCode(extension, options)).kind, 'unavailable');

	hold(cache, '1.108.0');
	assert.strictEqual((await resolveVsCode(extension, options)).version, '1.108.0');
});

test('the newest cached copy is chosen by number, and >= takes a later major', async t => {
	assert.strictEqual((await resolved(t, { cachedVersions: ['1.99.0', '1.108.0'], range: '>=1.90.0', api: refused })).version, '1.108.0');
	assert.strictEqual((await resolved(t, { cachedVersions: ['1.108.0', '2.0.0'], range: '>=1.90.0', api: refused })).version, '2.0.0');
});

test('a range of engines.vscode that cannot be judged is an error, and says which can', async t => {
	await assert.rejects(resolved(t, { range: '~1.107.0' }), /engines\.vscode is "~1\.107\.0".*\^x\.y\.z and >=x\.y\.z/);
});

const blockPage = '<html>\n<body>Blocked by policy</body>\n</html>';
// Answers of the version API that hold no list to take a version from, each with what the cause says of it.
const badAnswers = [
	...[403, 404, 500, 503].map(statusCode => [{ statusCode, headers: {}, body: '' }, `answered ${statusCode}`]),
	[{ statusCode: 200, headers: {}, body: blockPage }, 'answered 200 with no list of versions: <html> <body>Blocked by policy</body> </html>'],
	[{ statusCode: 200, headers: {}, body: '{"message":"blocked"}' }, 'answered 200 with no list of versions: {"message":"blocked"}'],
	[{ statusCode: 200, headers: {}, body: '' }, 'answered 200 with no list of versions: an empty body'],
];

test('a version API that answers badly leaves the newest whole cached copy', async t => {
	for (const [api, said] of badAnswers) {
		const found = await resolved(t, { cachedVersions: ['1.149.0', '1.150.0'], api });

		assert.deepStrictEqual(found, { kind: 'cached', version: '1.150.0', cause: `${releasesUrl} ${said}` });
	}
});

test('a version API that answers badly, with nothing cached, says what came back', async t => {
	for (const [api, said] of badAnswers) {
		assert.deepStrictEqual(await resolved(t, { api }), { kind: 'unavailable', cause: `${releasesUrl} ${said}` });
	}
});

test('of a long body that is no list, the cause holds the start', async t => {
	const found = await resolved(t, { api: { statusCode: 200, headers: {}, body: 'x'.repeat(5000) } });

	assert.match(found.cause, /: x+\.\.\.$/);
	assert.ok(found.cause.length < 300, `${found.cause.length}`);
});

test('a list with no version that the extension takes leaves none to be had', async t => {
	assert.strictEqual((await resolved(t, { api: releases('1.100.0') })).kind, 'unavailable');
});

test('a download host that answers with an error is left to the download, which fails on it', async t => {
	for (const statusCode of [403, 404, 500]) {
		for (const world of [{ update: { statusCode, headers: {} } }, { archive: { statusCode, headers: {} } }]) {
			assert.deepStrictEqual(await resolved(t, { cachedVersions: ['1.150.0'], ...world }), { kind: 'download', version: '1.151.1' });
		}
	}
});

test('only no answer, and a proxy\'s refusal of CONNECT, are "cannot be had"', () => {
	assert.strictEqual(refusalOf(archiveUrl, refused), `${archiveHost}: connect ECONNREFUSED`);
	assert.strictEqual(refusalOf(archiveUrl, { statusCode: 403, toConnect: true }), `${archiveHost}: the proxy answered 403 to CONNECT`);
	assert.strictEqual(refusalOf(archiveUrl, { statusCode: 502, toConnect: true }), `${archiveHost}: the proxy answered 502 to CONNECT`);
	for (const statusCode of [200, 302, 403, 404, 407, 500]) {
		assert.strictEqual(refusalOf(archiveUrl, { statusCode, headers: { via: 'proxy' } }), undefined, `${statusCode}`);
	}
});

// Node's https.get as the library calls it, answering each address with what `world` says of it: an error, silence, or a status, which
// is a proxy's answer to CONNECT where `toConnect`. Its source is also run in a process of its own, so it names nothing outside.
function fakeGet(world) {
	const { EventEmitter } = require('events');
	return (url, onResponse) => {
		const answer = world(url);
		const request = new EventEmitter();
		request.destroy = () => { request.destroyed = true; };
		setImmediate(() => {
			if (answer.silent) return;
			if (answer.error) { request.emit('error', Object.assign(new Error(answer.error), { code: answer.code })); return; }
			// The library's proxy agent reports the answer to CONNECT and then hands it on as the server's.
			if (answer.toConnect) request.emit('proxyConnect', { statusCode: answer.status, headers: {} });
			const response = new EventEmitter();
			Object.assign(response, { statusCode: answer.status, headers: answer.headers || {}, setEncoding() {} });
			onResponse(response);
			if (request.destroyed) return;

			if (answer.body) response.emit('data', answer.body);
			response.emit('end');
		});
		return request;
	};
}

const asks = (answer, options) => httpGet(releasesUrl, { get: fakeGet(() => answer), ...options });

test('a host whose name is not found gives no answer, which is "cannot be had"', async () => {
	const notFound = 'getaddrinfo ENOTFOUND update.code.visualstudio.com';

	const answer = await asks({ error: notFound, code: 'ENOTFOUND' });

	assert.deepStrictEqual(answer, { error: notFound, code: 'ENOTFOUND' });
	assert.strictEqual(refusalOf(releasesUrl, answer), `update.code.visualstudio.com: ${notFound}`);
});

test('a proxy\'s 403 to CONNECT is told from the same status of the server', async () => {
	const proxy = await asks({ status: 403, toConnect: true });
	const server = await asks({ status: 403 });

	assert.deepStrictEqual(proxy, { statusCode: 403, toConnect: true });
	assert.deepStrictEqual(server, { statusCode: 403, headers: {} });
});

test('an answer\'s body is read where it is wanted, and else the request is ended at its headers', async () => {
	const answer = { status: 200, body: '["1.151.1"]' };

	assert.deepStrictEqual(await asks(answer, { wantsBody: true }), { statusCode: 200, headers: {}, body: answer.body });
	assert.deepStrictEqual(await asks(answer), { statusCode: 200, headers: {} });
});

test('a server that says nothing gives no answer when the request\'s time is up', async () => {
	assert.deepStrictEqual(await asks({ silent: true }, { timeoutMs: 50 }), { error: 'no answer within 0.05 s', code: 'ETIMEDOUT' });
});

test('a request that is given up aborts the signal that its proxy\'s socket takes', async () => {
	const silent = fakeGet(() => ({ silent: true }));
	let signal;
	const get = (url, onResponse, givenUp) => {
		signal = givenUp;
		return silent(url, onResponse);
	};

	await httpGet(releasesUrl, { get, timeoutMs: 50 });

	assert.strictEqual(signal.aborted, true);
});

// Runs resolveVsCode with its own way of requesting, in a process with a cache of its own holding `cachedVersions`, the network answered
// by `world` (address part to answer, the first that the address holds) and an agent in the library's options, so that a request by
// another route, or one its proxy's socket could outlive, fails. It writes what it found, as JSON, to standard output.
function resolveInProcess(t, { cachedVersions = [], world, libraryFault }) {
	const home = emptyCache(t);
	const env = { ...process.env, HOME: home, LOCALAPPDATA: home, XDG_CACHE_HOME: home };
	for (const version of cachedVersions) hold(cacheDirectory(process.platform, env, home), version, { of: downloadPlatform() });
	const preload = path.join(home, 'network.js');
	fs.writeFileSync(preload, [
		'const Module = require("module");',
		'const load = Module._load;',
		'class LibraryAgent { constructor(proxy, options) { Object.assign(this, { proxy, options }); } }',
		'const urlToOptions = () => {',
		`	const fault = ${JSON.stringify(libraryFault || '')};`,
		'	if (fault) throw new Error(fault);',
		'	return { agent: new LibraryAgent("of the library") };',
		'};',
		'Module._load = function (name, ...rest) { return name === "@vscode/test-electron/out/util" ? { urlToOptions } : load.call(this, name, ...rest); };',
		`const world = ${JSON.stringify(world)};`,
		`const get = (${fakeGet})(url => world[Object.keys(world).find(part => url.includes(part))]);`,
		'require("https").get = (url, { agent }, onResponse) => {',
		'	if (!(agent instanceof LibraryAgent) || agent.proxy !== "of the library") throw new Error("not by the route of the library");',
		'	if (!(agent.options && agent.options.signal instanceof AbortSignal)) throw new Error("the socket of this agent takes no signal");',
		'	return get(url, onResponse);',
		'};',
	].join('\n'));
	const script = `require(${JSON.stringify(path.join(__dirname, 'vscodeCache.js'))}).resolveVsCode(${JSON.stringify(path.join(__dirname, '..'))})
		.then(found => process.stdout.write(JSON.stringify(found)));`;
	return spawnSync(process.execPath, ['--require', preload, '-e', script], { env, encoding: 'utf8', timeout: 30_000 });
}

// A version that the extension's own engines.vscode takes.
const taken = require('../package.json').engines.vscode.replace(/^\D+/, '');
const stable = { status: 200, body: JSON.stringify([taken]) };

test('the requests go by the route of the library, and its answers decide what is found', t => {
	const unresolved = { error: 'getaddrinfo ENOTFOUND update.code.visualstudio.com', code: 'ENOTFOUND' };
	const blocked = 'update.code.visualstudio.com: the proxy answered 403 to CONNECT';
	for (const [run, kind, cause] of [
		[{ cachedVersions: [taken], world: { '/api/': stable } }, 'cached'],
		[{ world: { '/api/': stable, archive: { status: 200 }, update: { status: 302, headers: { location: archiveUrl } } } }, 'download'],
		[{ world: { update: unresolved } }, 'unavailable', `update.code.visualstudio.com: ${unresolved.error}`],
		[{ world: { update: { status: 403, toConnect: true } } }, 'unavailable', blocked],
		[{ cachedVersions: [taken], world: { '/api/': { status: 503 } } }, 'cached', `${releasesUrl} answered 503`],
		[{ cachedVersions: [taken], world: { '/api/': { status: 200, body: blockPage } } }, 'cached'],
		[{ world: { '/api/': { status: 503 } } }, 'unavailable', `${releasesUrl} answered 503`],
		[{ world: { '/api/': { status: 200, body: blockPage } } }, 'unavailable'],
	]) {
		const out = resolveInProcess(t, run);

		assert.strictEqual(out.status, 0, out.stderr);
		const found = JSON.parse(out.stdout);
		assert.strictEqual(found.kind, kind, out.stdout);
		if (cause !== undefined) assert.strictEqual(found.cause, cause);
	}
});

test('a fault of the library rejects the finding, and is never taken as "cannot be had"', t => {
	const out = resolveInProcess(t, { world: { '/api/': stable }, libraryFault: 'the library is broken' });

	assert.deepStrictEqual([out.status, out.stdout], [1, '']);
	assert.match(out.stderr, /the library is broken/);
});

const copy = `vscode-${platform}-1.151.1`;
const coded = code => Object.assign(new Error(`connect ${code}`), { code });
// A try that the library ends with the fault itself, as its check of the version does.
const thrown = fault => () => { throw fault; };
// A try that the library gives up: the fault goes to its reporter alone, and what it throws names none.
const givenUp = fault => reporter => {
	reporter.error(fault);
	throw new Error('Failed to download and unzip VS Code 1.151.1');
};

// The library's download as vsCodeExecutable calls it: where the cache it is given lacks the copy, it begins one, does what
// `failures` says of this try, and makes it whole where that is nothing. `tries` collects where each try was made.
function fakeLibrary(failures, tries) {
	return async ({ cachePath, version, platform, reporter }) => {
		const directory = path.join(cachePath, `vscode-${platform}-${version}`);
		if (!fs.existsSync(path.join(directory, completeFile))) {
			tries.push(cachePath);
			fs.mkdirSync(directory);
			const failure = failures.shift();
			if (failure) failure(reporter);
			fs.writeFileSync(path.join(directory, completeFile), '');
		}

		return path.join(directory, 'code');
	};
}

// vsCodeExecutable for a cache of its own, with a fake network and library, and a clock that the waits and each failing try's
// `tryMs` alone move.
function taking(t, { failures = [], request = answers(), tryMs = 0 } = {}) {
	const cache = emptyCache(t);
	const tries = [];
	const waits = [];
	let time = 0;
	const slow = failures.map(failure => reporter => {
		time += tryMs;
		failure(reporter);
	});
	const executable = vsCodeExecutable(extensionTaking(t), {
		cache,
		platform,
		request,
		library: fakeLibrary(slow, tries),
		wait: async ms => {
			waits.push(ms);
			time += ms;
		},
		now: () => time,
	});
	return { cache, tries, waits, executable };
}

test('a download that a network error ends is tried again, with nothing of the ended try left', async t => {
	const { cache, tries, waits, executable } = taking(t, { failures: [thrown(coded('ETIMEDOUT'))] });

	assert.strictEqual(await executable, path.join(cache, copy, 'code'));
	assert.strictEqual(tries.length, 2);
	assert.deepStrictEqual(waits, [2_000]);
	assert.deepStrictEqual(fs.readdirSync(cache), [copy]);
});

test('an error that is not of the network is not tried again', async t => {
	for (const failure of [
		thrown(Object.assign(new Error('no space left on device'), { code: 'ENOSPC' })),
		thrown(new Error('Invalid version 1.151.1')),
		givenUp(new Error('Downloaded file checksum 00 does not match expected checksum ff')),
		givenUp('Failed to get VS Code archive location'),
	]) {
		const { cache, tries, waits, executable } = taking(t, { failures: [failure] });

		await assert.rejects(executable);
		assert.deepStrictEqual([tries.length, waits, fs.readdirSync(cache)], [1, [], []]);
	}

	for (const statusCode of [403, 404]) {
		const { waits, executable } = taking(t, { request: answers({ api: { statusCode, headers: {}, body: '' } }) });

		await assert.rejects(executable, new RegExp(`answered ${statusCode}`));
		assert.deepStrictEqual(waits, []);
	}
});

test('a download that a network error ends every time fails with its last error and the number of tries', async t => {
	const printed = t.mock.method(console, 'error', () => {});
	const failures = ['ETIMEDOUT', 'ECONNRESET', 'EAI_AGAIN', 'ECONNREFUSED'].map(code => thrown(coded(code)));

	const { cache, tries, waits, executable } = taking(t, { failures });

	await assert.rejects(executable, /after 4 of 4 tries: connect ECONNREFUSED/);
	assert.strictEqual(tries.length, 4);
	assert.deepStrictEqual(waits, [2_000, 6_000, 18_000]);
	assert.deepStrictEqual(fs.readdirSync(cache), []);
	const lines = printed.mock.calls.map(call => call.arguments.join(' ')).filter(line => / failed: /.test(line));
	assert.deepStrictEqual(lines, [
		'VS Code: try 1 of 4 failed: connect ETIMEDOUT; the next in 2 s',
		'VS Code: try 2 of 4 failed: connect ECONNRESET; the next in 6 s',
		'VS Code: try 3 of 4 failed: connect EAI_AGAIN; the next in 18 s',
		'VS Code: try 4 of 4 failed: connect ECONNREFUSED',
	]);
});

test('a network error is found where it is nested: the library\'s report, a cause, the errors of an AggregateError', async t => {
	class TimeoutError extends Error {}
	for (const failure of [
		givenUp(coded('ECONNRESET')),
		thrown(new Error('fetch failed', { cause: coded('UND_ERR_CONNECT_TIMEOUT') })),
		givenUp(new AggregateError([coded('ENOSPC'), coded('ENETUNREACH')], '')),
		givenUp(new TimeoutError('the server sent nothing')),
	]) {
		const { tries, executable } = taking(t, { failures: [failure] });

		await executable;
		assert.strictEqual(tries.length, 2);
	}
});

test('a question of the finding that the network fails, or that is answered 5xx or 429, is asked again', async t => {
	for (const [url, failed] of [
		[releasesUrl, { error: 'connect ETIMEDOUT', code: 'ETIMEDOUT' }],
		[releasesUrl, { statusCode: 503, headers: {}, body: '' }],
		[releasesUrl, { statusCode: 429, headers: {}, body: '' }],
		[downloadUrl('1.151.1'), { statusCode: 502, toConnect: true }],
		[archiveUrl, { error: 'read ECONNRESET', code: 'ECONNRESET' }],
	]) {
		const sound = answers();
		let failures = 1;
		const request = asked => asked === url && failures-- > 0 ? Promise.resolve(failed) : sound(asked);

		const { waits, executable } = taking(t, { request });

		await executable;
		assert.deepStrictEqual(waits, [2_000], `${url} ${JSON.stringify(failed)}`);
	}
});

test('no try begins so long after the first that the caller\'s deadline would end it at once', async t => {
	const failures = Array.from({ length: 4 }, () => thrown(coded('ETIMEDOUT')));

	const { tries, executable } = taking(t, { failures, tryMs: 100_000 });

	await assert.rejects(executable, /after 2 of 4 tries/);
	assert.strictEqual(tries.length, 2);
});

// The launcher finder, run with a finding that leaves a timer running, as a try of the library that was cut leaves its child.
test('the launcher finder ends once it has written the path, whatever a failed try left running', t => {
	const preload = path.join(emptyCache(t), 'finding.js');
	fs.writeFileSync(preload, [
		'const Module = require("module");',
		'const load = Module._load;',
		'const fakes = {',
		'	"./vscodeCache": { vsCodeExecutable: async () => { setInterval(() => {}, 1000); return "executable"; } },',
		'	"@vscode/test-electron": { resolveCliPathFromVSCodeExecutablePath: executable => "launcher of " + executable },',
		'};',
		'Module._load = function (name, ...rest) { return fakes[name] || load.call(this, name, ...rest); };',
	].join('\n'));

	const script = path.join(__dirname, 'vscode-cli.js');
	const out = spawnSync(process.execPath, ['--require', preload, script], { encoding: 'utf8', timeout: 10_000 });

	assert.deepStrictEqual([out.status, out.stdout], [0, 'launcher of executable\n']);
});
