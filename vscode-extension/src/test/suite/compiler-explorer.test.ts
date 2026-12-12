import * as assert from 'assert';
import * as vscode from 'vscode';
import type { GenerateIRResponse } from '../../compilerExplorerPanel';
import { activateMaxonExtension } from './fixtures';

const GenerateIRCommand = 'maxon.generateIR';

const serverDeadlineMs = 90000;

async function generateIR(source: string): Promise<GenerateIRResponse> {
	return await vscode.commands.executeCommand<GenerateIRResponse>(GenerateIRCommand, { source, filename: 'compiler_explorer.maxon' });
}

/** The Compiler Explorer's command, answered by the real compiler's `maxon/generateIR`. */
suite('Compiler Explorer', () => {
	suiteSetup(async function () {
		this.timeout(serverDeadlineMs);
		await activateMaxonExtension();
	});

	test('a program that compiles is answered with its Target IR and no error', async function () {
		this.timeout(serverDeadlineMs);

		const answer = await generateIR([
			'typealias Small = int(0 to 100)',
			'',
			'typealias Doubled = int(0 to 200)',
			'',
			'function twice(n Small) returns Doubled',
			'\treturn n * 2',
			"end 'twice'",
			'',
			'function main() returns ExitCode',
			'\treturn twice(21) as ExitCode',
			"end 'main'",
			''
		].join('\n'));

		assert.deepStrictEqual(answer.errors, []);
		assert.match(answer.ir, /^function twice params 1$/m, 'the IR holds no function twice');
		assert.match(answer.ir, /^function main params 0$/m, 'the IR holds no function main');
	});

	test('a program that does not compile is answered with no IR and its error at its 1-based line and column', async function () {
		this.timeout(serverDeadlineMs);

		const answer = await generateIR([
			'function main() returns ExitCode',
			'\treturn missingName',
			"end 'main'",
			''
		].join('\n'));

		assert.strictEqual(answer.ir, '');
		assert.deepStrictEqual(answer.errors, [{ message: "Undefined variable 'missingName'", line: 2, column: 9 }]);
	});
});
