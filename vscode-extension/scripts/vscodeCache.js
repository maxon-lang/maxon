// The VS Code that the end-to-end suite (src/test/runTest.ts) and the gate's step `driver tasks` (scripts/vscode-cli.js) run: one
// copy of each version for the user, outside every checkout, so that a new checkout downloads none.
//
// @vscode/test-electron empties a version's directory and unzips into it where it is, so two downloads into one cache would break
// each other's copy. Each download is therefore made in a directory of its own and renamed into the cache when it is whole.
//
// The package is required only where it is used, so that the tests of the cache run with none installed.

const fs = require('fs');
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
const progressStepPercent = 5;
const bytesPerMegabyte = 1024 * 1024;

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

		await new Promise(resolve => setTimeout(resolve, heldRenamePollMs));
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
			console.error(err);
		},
	};
}

// The executable of the newest VS Code that the extension at extensionDevelopmentPath takes, downloaded first where the cache holds
// none of that version.
async function vsCodeExecutable(extensionDevelopmentPath) {
	const { downloadAndUnzipVSCode } = require('@vscode/test-electron');
	const { fetchTargetInferredVersion } = require('@vscode/test-electron/out/download');
	const { systemDefaultPlatform: platform } = require('@vscode/test-electron/out/util');

	const cachePath = cacheDirectory();
	const reporter = progressReporter();
	const version = await fetchTargetInferredVersion({ cachePath, platform, extensionsDevelopmentPath: extensionDevelopmentPath, timeout: idleTimeoutMs });
	// The library replaces an Insiders copy where it is, which no other user of the cache survives.
	if (version.isInsiders) throw new Error(`no stable VS Code satisfies the engines.vscode of ${extensionDevelopmentPath}`);

	const download = into => downloadAndUnzipVSCode({ cachePath: into, version: version.id, platform, reporter, timeout: idleTimeoutMs });
	await cached(cachePath, `vscode-${platform}-${version.id}`, download);

	// The copy is there, so this only says where in it the executable is.
	return download(cachePath);
}

module.exports = { cacheDirectory, cached, vsCodeExecutable };
