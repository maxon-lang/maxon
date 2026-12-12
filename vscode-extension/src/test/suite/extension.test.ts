import * as assert from 'assert';
import * as vscode from 'vscode';
import * as myExtension from '../../extension';
import { contributedLanguage, documentSelector } from '../../languageManifest';
import { initLogger } from '../../logger';
import { registerAll } from '../../registration';
import { activateMaxonExtension, maxonExtension, openFixture, stageProject } from './fixtures';

suite('Extension Test Suite', () => {
	vscode.window.showInformationMessage('Start all tests.');

	test('Extension should be present', () => {
		assert.ok(maxonExtension());
	});

	test('Extension should activate', async function () {
		this.timeout(90000);

		const ext = await activateMaxonExtension();
		assert.strictEqual(ext.isActive, true);
	});

	test('Maxon language should be registered', () => {
		const languages = vscode.languages.getLanguages();
		return languages.then(langs => {
			assert.ok(langs.includes('maxon'), 'Maxon language should be registered');
		});
	});

	test('Extension exports activate and deactivate functions', () => {
		assert.strictEqual(typeof myExtension.activate, 'function');
		assert.strictEqual(typeof myExtension.deactivate, 'function');
	});
});

suite('Registration Test Suite', () => {
	test('a feature that fails to register is reported, and does not stop the registrations after it', async function () {
		this.timeout(90000);
		await activateMaxonExtension();

		const logged: string[] = [];
		initLogger({ info: (line: string) => logged.push(line) } as unknown as vscode.LogOutputChannel);
		const ctx = { subscriptions: [] as vscode.Disposable[] } as unknown as vscode.ExtensionContext;

		try {
			assert.doesNotThrow(
				() => myExtension.registerCompilerIndependentFeatures(ctx),
				'registering a feature the running extension already registered escaped activation'
			);

			assert.ok(
				logged.some(line => line.includes('Failed to register the Test Explorer')),
				`the failure to register the Test Explorer was not reported. The log said:\n${logged.join('\n')}`
			);
		} finally {
			ctx.subscriptions.forEach(registration => registration.dispose());
		}
	});

	test('a registration that fails disposes the registrations made before it, and is rethrown', () => {
		const disposed: string[] = [];
		const refusal = new Error('the second registration is refused');

		assert.throws(
			() => registerAll([
				() => new vscode.Disposable(() => disposed.push('first')),
				() => { throw refusal; },
				() => new vscode.Disposable(() => disposed.push('third'))
			]),
			(error: unknown) => error === refusal
		);
		assert.deepStrictEqual(disposed, ['first'], 'the registration made before the failure was left registered, or one after it was made');
	});
});

suite('Language Client Test Suite', () => {
	test('Should handle .maxon file extensions', async () => {
		const dir = stageProject('extension-language-id', {
			'main.maxon': "function main() returns ExitCode\n\treturn 0\nend 'main'\n"
		});

		const doc = await openFixture(dir, 'main.maxon');
		assert.strictEqual(doc.languageId, 'maxon', 'Document should be identified as Maxon language');
	});

	test('the language client selects a Maxon file on disk and an unsaved Maxon buffer', async () => {
		const dir = stageProject('extension-file-scheme', {
			'main.maxon': "function main() returns ExitCode\n\treturn 0\nend 'main'\n"
		});
		const selector = documentSelector(contributedLanguage(maxonExtension().packageJSON));

		const onDisk = await openFixture(dir, 'main.maxon');
		assert.ok(vscode.languages.match(selector, onDisk) > 0, 'a .maxon file on disk does not match the language client selector');

		const unsaved = await vscode.workspace.openTextDocument({ language: 'maxon', content: "function main() returns ExitCode\n\treturn 0\nend 'main'\n" });
		assert.strictEqual(unsaved.uri.scheme, 'untitled');
		assert.ok(vscode.languages.match(selector, unsaved) > 0, 'an unsaved Maxon buffer does not match the language client selector');
	});
});

suite('Deactivation Test Suite', () => {
	// ⚠ This is NOT the module VS Code activated. The manifest's `main` is the esbuild bundle in
	// `dist/`, and a test imports `out/` — two instances, so this one holds no client and stopping it
	// leaves the running server alone. That is what makes the no-client path testable at all.
	test('Deactivate should handle no client gracefully', () => {
		assert.strictEqual(myExtension.deactivate(), undefined);
	});
});
