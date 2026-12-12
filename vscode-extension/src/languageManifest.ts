/**
 * The language the manifest contributes, its first entry of `contributes.languages`. The manifest is the one list of the
 * file extensions that are Maxon documents: the language client, the file watcher, the activation events and the Claude
 * Code plugin's `.lsp.json` are all held to it.
 */
export interface ContributedLanguage {
	id: string;
	extensions: string[];
}

export function contributedLanguage(manifest: unknown): ContributedLanguage {
	const languages = (manifest as { contributes?: { languages?: unknown; }; } | undefined)?.contributes?.languages;
	if (!Array.isArray(languages) || languages.length === 0) {
		throw new Error('the manifest contributes no language');
	}

	const { id, extensions } = languages[0] as { id?: unknown; extensions?: unknown; };
	if (typeof id !== 'string' || !Array.isArray(extensions) || extensions.length === 0 || !extensions.every(one => typeof one === 'string' && one.startsWith('.'))) {
		throw new Error(`the manifest's first language is not an id with a list of file extensions: ${JSON.stringify(languages[0])}`);
	}

	return { id, extensions };
}

/**
 * Every document of the language, whatever its scheme: the server checks a document that is no file, an unsaved buffer
 * included, as a program of its own.
 */
export function documentSelector(language: ContributedLanguage): { language: string; }[] {
	return [{ language: language.id }];
}

/** A file of any of the language's extensions, in any directory. */
export function watchedFilesGlob(language: ContributedLanguage): string {
	return `**/*{${language.extensions.join(',')}}`;
}
