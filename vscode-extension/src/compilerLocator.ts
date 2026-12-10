import * as fs from 'fs';
import * as os from 'os';
import { installedCompilerPath } from './installerOptions';

const isWindows = os.platform() === 'win32';

export const compilerBinaryName = isWindows ? 'maxon.exe' : 'maxon';

export const NoCompilerMessage = 'No Maxon compiler was found. Set `maxon.serverPath` or install Maxon, then reload the window.';

export function noLanguageServerMessage(compiler: string): string {
	return `The Maxon compiler at ${compiler} has no language server: \`maxon lsp\` ended before it answered. Install the current Maxon to get one.`;
}

export type CompilerSource = 'setting' | 'path' | 'install';

export interface CompilerChoice {
	executable: string;
	source: CompilerSource;
}

export type LookupNotice = { kind: 'settingPointsAtNothing'; configured: string; };

export interface CompilerLookup {
	choice: CompilerChoice | undefined;
	notices: LookupNotice[];
}

export interface CompilerSearch {
	configuredPath: string;
	installRoot: string;
	binaryName: string;
	findOnPath(): Promise<string>;
	isExecutable(candidate: string): Promise<boolean>;
}

// `fs.access(X_OK)` alone passes a directory, and on Windows any existing path.
export async function isExecutableFile(candidate: string): Promise<boolean> {
	try {
		const info = await fs.promises.stat(candidate);
		if (!info.isFile()) {
			return false;
		}

		if (!isWindows) {
			await fs.promises.access(candidate, fs.constants.X_OK);
		}

		return true;
	} catch {
		return false;
	}
}

// Only a compiler to launch is found here: which compiler answers a checkout's session is the
// compiler's own decision, which `maxon lsp` makes and `maxon/compiler` reports. The install directory
// is searched directly because a VS Code started from the dock or the Start menu does not see the
// `PATH` a shell profile sets.
export async function locateCompiler(search: CompilerSearch): Promise<CompilerLookup> {
	const notices: LookupNotice[] = [];
	const found = (executable: string, source: CompilerSource): CompilerLookup => ({ choice: { executable, source }, notices });

	if (search.configuredPath) {
		if (await search.isExecutable(search.configuredPath)) {
			return found(search.configuredPath, 'setting');
		}
		notices.push({ kind: 'settingPointsAtNothing', configured: search.configuredPath });
	}

	const onPath = await search.findOnPath();
	if (onPath) {
		return found(onPath, 'path');
	}

	const installed = installedCompilerPath(search.installRoot, search.binaryName);
	if (await search.isExecutable(installed)) {
		return found(installed, 'install');
	}

	return { choice: undefined, notices };
}

export function compilerToRestartOn(current: string, lookup: CompilerLookup): string {
	return lookup.choice ? lookup.choice.executable : current;
}
