// Prints the path of the command-line launcher of the VS Code that the end-to-end suite runs (src/test/runTest.ts), downloading it
// first into the same cache when the cache does not hold it. The gate's step `driver tasks` puts the launcher's directory first on
// PATH for `maxon run install-extension`, which starts `code`. Standard output holds that path alone; the download says nothing.
//
// Run with:  node scripts/vscode-cli.js

const path = require('path');
const { downloadAndUnzipVSCode, resolveCliPathFromVSCodeExecutablePath, SilentReporter } = require('@vscode/test-electron');

// The end-to-end suite's cache (runTest.ts's VsCodeCacheDirectory), so the two download VS Code once between them.
const cachePath = path.join(__dirname, '..', '.vscode-test');

downloadAndUnzipVSCode({ cachePath, reporter: new SilentReporter() })
	.then(executable => process.stdout.write(`${resolveCliPathFromVSCodeExecutablePath(executable)}\n`))
	.catch(err => {
		console.error(err);
		process.exit(1);
	});
