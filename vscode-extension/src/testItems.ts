import * as vscode from 'vscode';

export function childList(item: vscode.TestItem): vscode.TestItem[] {
	const out: vscode.TestItem[] = [];
	item.children.forEach(c => out.push(c));
	return out;
}

const TestExplorerSection = 'maxon.testExplorer';
const RunDeadlineKey = 'runDeadlineSeconds';
const MillisecondsPerSecond = 1000;

/** The bound of a run's compiler process, from `maxon.testExplorer.runDeadlineSeconds`, or undefined where it is unset. */
export function runDeadlineMs(): number | undefined {
	const value = vscode.workspace.getConfiguration(TestExplorerSection).get<unknown>(RunDeadlineKey);
	if (value === undefined) return undefined;

	if (typeof value !== 'number' || !Number.isInteger(value) || value < 1) {
		throw new Error(`${TestExplorerSection}.${RunDeadlineKey} is ${JSON.stringify(value)}: it takes a whole number of seconds, at least 1, or no value for no bound`);
	}

	return value * MillisecondsPerSecond;
}

/** One line of a child's output in the run log, which wants `\r\n` whatever the child wrote. */
export function appendRunOutput(run: vscode.TestRun, line: string): void {
	run.appendOutput(line.replace(/\r?\n?$/, '') + '\r\n');
}
