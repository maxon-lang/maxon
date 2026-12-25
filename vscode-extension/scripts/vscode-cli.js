// Prints the path of the command-line launcher of the VS Code that the end-to-end suite runs (src/test/runTest.ts), downloading it
// first into the user's cache (vscodeCache.js) when that does not hold it. The gate's step `driver tasks` puts the launcher's
// directory first on PATH for `maxon run install-extension`, which starts `code`. Standard output holds that path alone; the
// download's progress is on standard error.
//
// Run with:  node scripts/vscode-cli.js

const path = require('path');
const { resolveCliPathFromVSCodeExecutablePath } = require('@vscode/test-electron');
const { vsCodeExecutable } = require('./vscodeCache');

// The exit is explicit: a program that vsCodeExecutable left running would else keep this process alive until the caller's deadline.
vsCodeExecutable(path.join(__dirname, '..'))
	.then(executable => process.stdout.write(`${resolveCliPathFromVSCodeExecutablePath(executable)}\n`, () => process.exit(0)))
	.catch(err => {
		console.error(err);
		process.exit(1);
	});
