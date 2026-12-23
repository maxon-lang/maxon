// Says whether the VS Code that vscode-cli.js would take can be had, downloading nothing. Standard output holds one line, `cached`,
// `reachable` or `unreachable: <cause>`, and the exit code is 0; the gate reads that line. Anything unexpected goes to standard
// error, with exit code 1.
//
// Run with:  node scripts/vscode-reach.js

const path = require('path');
const { resolveVsCode } = require('./vscodeCache');

function reachLine(found) {
	switch (found.kind) {
		case 'cached':
			return 'cached';
		case 'download':
		// The server answered, so the step runs, and fails on that answer.
		case 'failed':
			return 'reachable';
		case 'unavailable':
			return `unreachable: ${found.cause.replace(/\s+/g, ' ').trim()}`;
		default:
			throw new Error(`no line for a VS Code that is ${found.kind}`);
	}
}

if (require.main === module) {
	resolveVsCode(path.join(__dirname, '..'))
		.then(found => process.stdout.write(`${reachLine(found)}\n`))
		.catch(err => {
			console.error(err);
			process.exitCode = 1;
		});
}

module.exports = { reachLine };
