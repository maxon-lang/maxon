// The VS Code that the end-to-end suite (src/test/runTest.ts) and the gate's step `driver tasks` (scripts/vscode-cli.js) run: one
// copy of each version for the user, outside every checkout, so that a new checkout downloads none.
//
// @vscode/test-electron empties a version's directory and unzips into it where it is, so two downloads into one cache would break
// each other's copy. Each download is therefore made in a directory of its own and renamed into the cache when it is whole.
//
// resolveVsCode alone decides which version that is and whether it can be had.
//
// The package is required only where it is used, so that the tests of the cache run with none installed.

const fs = require('fs');
const https = require('https');
const os = require('os');
const path = require('path');

// The file the library writes into a version's directory once the copy is whole.
const completeFile = 'is-complete';
// A download's own directory in the cache, named for the process that makes it.
const downloadPrefix = '.download-';
// How long the library waits for a server that sends nothing at all. The whole download's bound is the caller's.
const idleTimeoutMs = 15_000;
// Windows refuses to rename a directory while a scanner still reads a file that was just written into it.
const heldRenameCodes = ['EPERM', 'EACCES', 'EBUSY'];
const heldRenameBoundMs = 60_000;
const heldRenamePollMs = 500;
// The tries at finding and downloading VS Code that the network fails, the first among them, and the growing waits between them.
const downloadTries = 4;
const firstRetryWaitMs = 2_000;
const retryWaitGrowth = 3;
// No try begins later than this after the first did: the gate's step `driver tasks` ends the whole download at a deadline, and a
// try that begins near it would only replace the error of the one before with that.
const lastTryBeginBoundMs = 150_000;
// The codes of the errors that another try can cure, besides those with the prefix.
const networkCodes = new Set([
	'EAI_AGAIN', 'ECONNABORTED', 'ECONNREFUSED', 'ECONNRESET', 'EHOSTUNREACH', 'ENETDOWN', 'ENETRESET', 'ENETUNREACH', 'ENOTFOUND',
	'EPIPE', 'ERR_SOCKET_CONNECTION_TIMEOUT', 'ERR_STREAM_PREMATURE_CLOSE', 'ETIMEDOUT',
]);
const networkCodePrefix = 'UND_ERR_';
// The library's own error for a server that sends nothing has no code, only the name of its class.
const libraryTimeoutName = 'TimeoutError';
const tooManyRequests = 429;
const firstServerError = 500;
const progressStepPercent = 5;
const bytesPerMegabyte = 1024 * 1024;
const releasesUrl = 'https://update.code.visualstudio.com/api/releases/stable?released=true';
// How long one request waits for its whole answer.
const requestBoundMs = 9_000;
// How much of a body that holds no list of versions the cause shows.
const shownBodyLength = 100;

function cacheDirectory(platform = process.platform, env = process.env, home = os.homedir()) {
	const paths = platform === 'win32' ? path.win32 : path.posix;
	let userCache;
	if (platform === 'win32') {
		userCache = env.LOCALAPPDATA || paths.join(home, 'AppData', 'Local');
	} else if (platform === 'darwin') {
		userCache = paths.join(home, 'Library', 'Caches');
	} else {
		// The XDG specification has a relative path ignored.
		userCache = env.XDG_CACHE_HOME && paths.isAbsolute(env.XDG_CACHE_HOME) ? env.XDG_CACHE_HOME : paths.join(home, '.cache');
	}

	return paths.join(userCache, 'maxon', 'vscode-test');
}

function isComplete(directory) {
	return fs.existsSync(path.join(directory, completeFile));
}

function isRunning(pid) {
	try {
		process.kill(pid, 0);
		return true;
	} catch (err) {
		return err.code === 'EPERM';
	}
}

const sleep = ms => new Promise(resolve => setTimeout(resolve, ms));

// Whether another try can cure err: a fault of the network, or the answer of a server that is busy or broken, held by err itself,
// its cause or the errors of an AggregateError.
function isNetworkError(err) {
	if (!(err instanceof Error)) return false;

	return networkCodes.has(err.code) || String(err.code).startsWith(networkCodePrefix) || err.constructor.name === libraryTimeoutName
		|| err.status === tooManyRequests || err.status >= firstServerError
		|| isNetworkError(err.cause) || (err.errors ?? []).some(isNetworkError);
}

// err on one line, followed by what its cause says beyond it.
function describeFailure(err) {
	if (!(err instanceof Error)) return String(err).replace(/\s+/g, ' ');

	const own = (err.message || (err.errors ?? []).map(describeFailure).join(', ') || String(err.code)).replace(/\s+/g, ' ');
	const under = err.cause === undefined ? '' : describeFailure(err.cause);
	return own.includes(under) ? own : `${own}: ${under}`;
}

// What `attempt` gives, tried again while the network fails it, with a line for each failed try.
async function withNetworkRetries(attempt, { wait, now }) {
	const began = now();
	let waitMs = firstRetryWaitMs;
	for (let tried = 1; ; tried += 1) {
		try {
			return await attempt();
		} catch (err) {
			const curable = isNetworkError(err);
			const again = curable && tried < downloadTries && now() + waitMs - began <= lastTryBeginBoundMs;
			console.error(`VS Code: try ${tried} of ${downloadTries} failed: ${describeFailure(err)}${again ? `; the next in ${waitMs / 1000} s` : ''}`);
			if (!curable) throw err;
			if (!again) throw new Error(`the download failed after ${tried} of ${downloadTries} tries: ${describeFailure(err)}`, { cause: err });

			await wait(waitMs);
			waitMs *= retryWaitGrowth;
		}
	}
}

// What a download that was ended left: no process will finish it.
function removeAbandoned(cache) {
	for (const entry of fs.readdirSync(cache)) {
		if (!entry.startsWith(downloadPrefix)) continue;

		const owner = Number.parseInt(entry.slice(downloadPrefix.length), 10);
		if (!isRunning(owner)) fs.rmSync(path.join(cache, entry), { recursive: true, force: true });
	}
}

async function moveIntoPlace(made, directory) {
	const deadline = Date.now() + heldRenameBoundMs;
	for (;;) {
		try {
			fs.renameSync(made, directory);
			return;
		} catch (err) {
			// Another download arrived first.
			if (isComplete(directory)) return;

			if (fs.existsSync(directory)) throw new Error(`${directory} is there without its ${completeFile}: remove it and run this again`);
			if (!heldRenameCodes.includes(err.code) || Date.now() >= deadline) throw err;
		}

		await sleep(heldRenamePollMs);
	}
}

// The directory `name` of the cache, which `download` is asked to make, in a directory it is given, only where the cache lacks it.
async function cached(cache, name, download) {
	const directory = path.join(cache, name);
	if (isComplete(directory)) return directory;

	fs.mkdirSync(cache, { recursive: true });
	removeAbandoned(cache);
	const own = fs.mkdtempSync(path.join(cache, `${downloadPrefix}${process.pid}-`));
	try {
		await download(own);
		const made = path.join(own, name);
		if (!isComplete(made)) throw new Error(`the download left no whole copy at ${made}`);

		await moveIntoPlace(made, directory);
	} finally {
		fs.rmSync(own, { recursive: true, force: true });
	}

	return directory;
}

// Progress goes to standard error, since vscode-cli.js's standard output holds a path alone; a download that is ended for running
// too long is reported with the last of these lines.
function progressReporter() {
	let reported = -1;
	return {
		report(progress) {
			if (progress.stage !== 'downloading') {
				reported = -1;
				console.error(`VS Code: ${progress.stage}${progress.version ? ` ${progress.version}` : ''}${progress.error ? `: ${progress.error}` : ''}`);
				return;
			}

			const percent = Math.floor(progress.bytesSoFar * 100 / progress.totalBytes / progressStepPercent) * progressStepPercent;
			if (percent > reported) {
				reported = percent;
				console.error(`VS Code: ${percent}% of ${Math.round(progress.totalBytes / bytesPerMegabyte)} MB from ${progress.url}`);
			}
		},
		error(err) {
			this.fault = err;
		},
	};
}

// The name the library gives this machine's VS Code, in its downloads and their directories.
function downloadPlatform(system = process.platform, arch = process.arch) {
	if (system === 'win32') return arch === 'arm64' ? 'win32-arm64-archive' : 'win32-x64-archive';
	if (system === 'darwin') return arch === 'arm64' ? 'darwin-arm64' : 'darwin';
	if (arch === 'arm64') return 'linux-arm64';

	return arch === 'arm' ? 'linux-armhf' : 'linux-x64';
}

// The name of a version's directory in the cache.
function copyName(platform, version) {
	return `vscode-${platform}-${version}`;
}

// The three numbers of a released version, or undefined for any other text.
function versionNumbers(version) {
	const found = /^(\d+)\.(\d+)\.(\d+)$/.exec(version);
	return found ? found.slice(1).map(Number) : undefined;
}

function compareVersions(a, b) {
	const [first, second] = [versionNumbers(a), versionNumbers(b)];
	const differs = first.findIndex((number, at) => number !== second[at]);
	return differs < 0 ? 0 : first[differs] - second[differs];
}

// Whether a version satisfies the engines.vscode of the extension at extensionDevelopmentPath.
function enginesTest(extensionDevelopmentPath) {
	const manifest = path.join(extensionDevelopmentPath, 'package.json');
	const range = JSON.parse(fs.readFileSync(manifest, 'utf8')).engines.vscode;
	const form = /^(\^|>=)([1-9]\d*\.\d+\.\d+)$/.exec(range);
	if (!form) throw new Error(`${manifest}: engines.vscode is ${JSON.stringify(range)}, and vscodeCache.js judges ^x.y.z and >=x.y.z alone, x above 0`);

	const [, operator, least] = form;
	const sameMajor = version => versionNumbers(version)[0] === versionNumbers(least)[0];
	return version => versionNumbers(version) !== undefined && compareVersions(version, least) >= 0 && (operator === '>=' || sameMajor(version));
}

// The versions that the cache holds whole for the platform, the newest last.
function cachedVersions(cache, platform) {
	const prefix = copyName(platform, '');
	const entries = fs.existsSync(cache) ? fs.readdirSync(cache) : [];
	return entries
		.filter(entry => entry.startsWith(prefix))
		.map(entry => entry.slice(prefix.length))
		.filter(version => versionNumbers(version) !== undefined && isComplete(path.join(cache, copyName(platform, version))))
		.sort(compareVersions);
}

// Node's https.get with the library's own options, so that a question goes by the route of the library's download: through its proxy
// agent where npm's proxy settings are there, else as Node goes by default.
//
// A request destroyed before its proxy answers the CONNECT leaves the agent's socket open, which keeps this process running. Only the
// agent can give that socket a signal, so each request has an agent of its own, made as the library makes it.
function libraryGet(url, onResponse, givenUp) {
	const options = require('@vscode/test-electron/out/util').urlToOptions(url);
	if (options.agent) options.agent = new options.agent.constructor(options.agent.proxy, { signal: givenUp });

	return https.get(url, options, onResponse);
}

// What came of one GET: the server's { statusCode, headers, body } (the body only where it is wanted), a proxy's
// { statusCode, toConnect: true } where it refused the CONNECT, or { error, code } where nothing answered.
function httpGet(url, { get = libraryGet, timeoutMs = requestBoundMs, wantsBody = false } = {}) {
	return new Promise(resolve => {
		// The library's proxy agent hands a refusal of the CONNECT on as if the server had answered: only its event tells them apart.
		let proxyStatus;
		let timer;
		let request;
		const givenUp = new AbortController();
		const settle = answer => {
			clearTimeout(timer);
			resolve(proxyStatus === undefined ? answer : { statusCode: proxyStatus, toConnect: true });
			request.destroy();
			givenUp.abort();
		};
		const failed = err => settle({ error: err.message || err.code, ...(err.code && { code: err.code }) });

		request = get(url, response => {
			const { statusCode, headers } = response;
			if (!wantsBody) {
				settle({ statusCode, headers });
				return;
			}

			let body = '';
			response.setEncoding('utf8');
			response.on('data', chunk => { body += chunk; });
			response.on('end', () => settle({ statusCode, headers, body }));
			response.on('error', failed);
		}, givenUp.signal);
		request.on('proxyConnect', connect => {
			if (connect.statusCode !== 200) proxyStatus = connect.statusCode;
		});
		request.on('error', failed);
		const silent = () => Object.assign(new Error(`no answer within ${timeoutMs / 1000} s`), { code: 'ETIMEDOUT' });
		timer = setTimeout(() => failed(silent()), timeoutMs);
	});
}

// Why `url` cannot be had, or undefined where its server answered, with whatever status: only no answer at all, and a proxy's refusal
// of the CONNECT, mean that. A status that comes as an ordinary response is the server's, a 403 too.
function refusalOf(url, answer) {
	const { host } = new URL(url);
	if (answer.error !== undefined) return `${host}: ${answer.error}`;
	if (answer.toConnect) return `${host}: the proxy answered ${answer.statusCode} to CONNECT`;

	return undefined;
}

// Why the archive of a version cannot be had, or undefined: the update host is asked, then the host its redirect names.
async function downloadRefusal(version, platform, request) {
	const url = `https://update.code.visualstudio.com/${version}/${platform}/stable?released=true`;
	const answer = await request(url);
	const refused = refusalOf(url, answer);
	if (refused !== undefined || answer.statusCode !== 302 || !answer.headers.location) return refused;

	const archive = new URL(answer.headers.location, url).href;
	return refusalOf(archive, await request(archive));
}

// The list that the body holds, or undefined for any other body, as a block page is.
function listIn(body) {
	try {
		const parsed = JSON.parse(body);
		return Array.isArray(parsed) ? parsed : undefined;
	} catch (err) {
		if (err instanceof SyntaxError) return undefined;
		throw err;
	}
}

// The start of a body, on one line.
function shownBody(body) {
	const line = body.replace(/\s+/g, ' ').trim();
	if (line === '') return 'an empty body';

	return line.length > shownBodyLength ? `${line.slice(0, shownBodyLength)}...` : line;
}

// The VS Code for the extension at extensionDevelopmentPath, downloading nothing:
//   { kind: 'cached', version, cause }  a whole copy of the cache; `cause` is there where it stands in for one that is not to be had
//   { kind: 'download', version }       the newest that the extension takes, which the cache lacks
//   { kind: 'unavailable', cause }      none can be had
async function resolveVsCode(extensionDevelopmentPath, { cache = cacheDirectory(), platform = downloadPlatform(), request = httpGet } = {}) {
	const fits = enginesTest(extensionDevelopmentPath);
	const insteadOfWanted = cause => {
		const version = cachedVersions(cache, platform).filter(fits).pop();
		return version === undefined ? { kind: 'unavailable', cause } : { kind: 'cached', version, cause };
	};

	const releases = await request(releasesUrl, { wantsBody: true });
	const unreached = refusalOf(releasesUrl, releases);
	if (unreached !== undefined) return insteadOfWanted(unreached);
	if (releases.statusCode !== 200) return insteadOfWanted(`${releasesUrl} answered ${releases.statusCode}`);

	// The list is of the stable versions, the newest first.
	const list = listIn(releases.body);
	if (list === undefined) return insteadOfWanted(`${releasesUrl} answered 200 with no list of versions: ${shownBody(releases.body)}`);

	const wanted = list.find(fits);
	if (wanted === undefined) return { kind: 'unavailable', cause: `no stable VS Code satisfies the engines.vscode of ${extensionDevelopmentPath}` };
	if (isComplete(path.join(cache, copyName(platform, wanted)))) return { kind: 'cached', version: wanted };

	const refused = await downloadRefusal(wanted, platform, request);
	return refused === undefined ? { kind: 'download', version: wanted } : insteadOfWanted(refused);
}

// The library's download of the version into a directory. The error that it throws for a download it gives up names no fault: that
// goes to the reporter alone, so it is made the error's cause.
function libraryDownload(library, version, platform) {
	return async into => {
		const reporter = progressReporter();
		try {
			return await library({ cachePath: into, version, platform, reporter, timeout: idleTimeoutMs });
		} catch (err) {
			if (reporter.fault !== undefined) err.cause = reporter.fault;
			throw err;
		}
	};
}

// An answer of httpGet as an error that isNetworkError judges.
function answerAsError({ error, code, statusCode }) {
	if (error !== undefined) return Object.assign(new Error(error), { code });

	return Object.assign(new Error(`answered ${statusCode}`), { status: statusCode });
}

// The executable of the VS Code that resolveVsCode names for the extension at extensionDevelopmentPath, downloaded first where that
// calls for it. A try of the library that the network cut can leave a program of its own running, so a caller ends its process
// with process.exit.
async function vsCodeExecutable(extensionDevelopmentPath, {
	cache = cacheDirectory(),
	platform = downloadPlatform(),
	request = httpGet,
	library = require('@vscode/test-electron').downloadAndUnzipVSCode,
	wait = sleep,
	now = Date.now,
} = {}) {
	return withNetworkRetries(async () => {
		// The cause of an 'unavailable' is text alone: this is the error of the network among its questions.
		let fault;
		const noting = async (url, options) => {
			const answer = await request(url, options);
			const failed = answerAsError(answer);
			if (isNetworkError(failed)) fault = failed;
			return answer;
		};

		const found = await resolveVsCode(extensionDevelopmentPath, { cache, platform, request: noting });
		switch (found.kind) {
			case 'cached':
				if (found.cause !== undefined) console.error(`VS Code: taking the cached ${found.version}, since ${found.cause}`);
				break;
			case 'download':
				break;
			case 'unavailable':
				throw new Error(`no VS Code to run: ${found.cause}`, { cause: fault });
			default:
				throw new Error(`no way to take a VS Code that is ${found.kind}`);
		}

		const download = libraryDownload(library, found.version, platform);
		await cached(cache, copyName(platform, found.version), download);

		// The copy is there, so this only says where in it the executable is.
		return download(cache);
	}, { wait, now });
}

module.exports = { cacheDirectory, cached, downloadPlatform, httpGet, refusalOf, resolveVsCode, vsCodeExecutable };
