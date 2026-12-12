import * as assert from 'assert';
import * as fs from 'fs';
import * as path from 'path';
import { contributedLanguage, documentSelector, watchedFilesGlob } from '../../languageManifest';

const extensionRoot = path.resolve(__dirname, '../../..');
const manifest = JSON.parse(fs.readFileSync(path.join(extensionRoot, 'package.json'), 'utf8')) as { activationEvents: string[]; };
const pluginServers = JSON.parse(fs.readFileSync(path.resolve(extensionRoot, '../claude-code-plugin/.lsp.json'), 'utf8')) as Record<string, { extensionToLanguage: Record<string, string>; }>;

// The spec suite's controller is the one activation that is not a Maxon document: a checkout's `specs/`.
const SpecSuiteActivation = 'workspaceContains:specs/*.md';

suite('the manifest is the one list of Maxon documents', () => {
	const language = contributedLanguage(manifest);

	test('the extension activates on a workspace that holds a file of each extension, and on nothing else but the spec suite', () => {
		const expected = [...language.extensions.map(extension => `workspaceContains:**/*${extension}`), SpecSuiteActivation];

		assert.deepStrictEqual([...manifest.activationEvents].sort(), expected.sort());
	});

	test('the language client selects documents by the language id alone', () => {
		assert.deepStrictEqual(documentSelector(language), [{ language: language.id }]);
	});

	test('the watcher sees a file of each extension in any directory, and no other file', () => {
		const glob = watchedFilesGlob(language);

		for (const extension of language.extensions) {
			assert.ok(path.matchesGlob(`a/b/name${extension}`, glob), `${glob} does not match a ${extension} file`);
			assert.ok(path.matchesGlob(`name${extension}`, glob), `${glob} does not match a ${extension} file at the root`);
		}
		assert.ok(!path.matchesGlob('a/b/name.md', glob), `${glob} matches a .md file`);
	});

	test("the Claude Code plugin's language server serves exactly the extensions, as the language", () => {
		const servers = Object.values(pluginServers);
		assert.strictEqual(servers.length, 1, `the plugin declares ${servers.length} language servers`);

		const mapping = servers[0].extensionToLanguage;
		assert.deepStrictEqual(Object.keys(mapping).sort(), [...language.extensions].sort());
		for (const [extension, id] of Object.entries(mapping)) {
			assert.strictEqual(id, language.id, `the plugin maps ${extension} to ${id}`);
		}
	});

	test('a manifest that contributes no language, or one without its extensions, is refused', () => {
		assert.throws(() => contributedLanguage({ contributes: {} }), /contributes no language/);
		assert.throws(() => contributedLanguage({ contributes: { languages: [{ id: 'maxon' }] } }), /not an id with a list of file extensions/);
		assert.throws(() => contributedLanguage({ contributes: { languages: [{ id: 'maxon', extensions: ['maxon'] }] } }), /not an id with a list of file extensions/);
	});
});
