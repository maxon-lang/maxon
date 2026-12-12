import * as assert from 'assert';
import * as vscode from 'vscode';
import type { LanguageClient } from 'vscode-languageclient/node';
import { contributedLanguage } from '../../languageManifest';
import { activateMaxonExtension } from './fixtures';

interface ContributingManifest {
	contributes: {
		commands: { command: string; }[];
		semanticTokenTypes?: { id: string; }[];
		semanticTokenScopes?: { language?: string; scopes: Record<string, string[]>; }[];
	};
}

// The token types VS Code itself colours, as its token classification registry names them; a type outside them is
// coloured only through a scope the manifest contributes for it.
const StandardTokenTypes = new Set([
	'comment', 'string', 'keyword', 'number', 'regexp', 'operator', 'namespace', 'type', 'struct', 'class', 'interface',
	'enum', 'typeParameter', 'function', 'member', 'method', 'macro', 'variable', 'parameter', 'property', 'enumMember',
	'event', 'decorator', 'label'
]);

const serverDeadlineMs = 90000;

suite('What the manifest contributes', () => {
	let manifest: ContributingManifest;
	let client: LanguageClient;

	suiteSetup(async function () {
		this.timeout(serverDeadlineMs);

		const ext = await activateMaxonExtension();
		manifest = ext.packageJSON as ContributingManifest;
		const running = (ext.exports as { getClient(): LanguageClient | undefined; } | undefined)?.getClient();

		assert.ok(running, 'the extension activated without a language client — no compiler was found');
		client = running;
	});

	test('every command the manifest contributes is registered', async () => {
		const registered = new Set(await vscode.commands.getCommands(true));
		const missing = manifest.contributes.commands.map(one => one.command).filter(command => !registered.has(command));

		assert.deepStrictEqual(missing, [], `the manifest contributes commands the extension never registers: ${missing.join(', ')}`);
	});

	test("every token type of the server's legend is one VS Code colours, or one the manifest contributes with a scope", () => {
		const legend = (client.initializeResult?.capabilities.semanticTokensProvider as { legend?: { tokenTypes: string[]; }; } | undefined)?.legend;
		assert.ok(legend, 'the server advertises no semantic token legend');

		const languageId = contributedLanguage(manifest).id;
		const contributed = new Set((manifest.contributes.semanticTokenTypes ?? []).map(one => one.id));
		const scoped = new Set((manifest.contributes.semanticTokenScopes ?? [])
			.filter(one => one.language === languageId)
			.flatMap(one => Object.entries(one.scopes).filter(([, scopes]) => scopes.length > 0).map(([tokenType]) => tokenType)));

		const uncoloured = legend.tokenTypes.filter(tokenType => !StandardTokenTypes.has(tokenType) && !(contributed.has(tokenType) && scoped.has(tokenType)));

		assert.deepStrictEqual(uncoloured, [], `the legend names token types no theme can colour: ${uncoloured.join(', ')}`);
	});
});
