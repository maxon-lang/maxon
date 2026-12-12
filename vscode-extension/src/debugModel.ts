import * as fs from 'fs';
import { isObject } from './jsonDocument';

export const MaxonDebugType = 'maxon';
export const DapCommand = 'dap';
export const MaxonTestVerdictEvent = 'maxonTestVerdict';

export type MaxonTestVerdict = 'passed' | 'failed' | 'leaked' | 'errored';

const KnownTestVerdicts: ReadonlySet<string> = new Set<MaxonTestVerdict>(['passed', 'failed', 'leaked', 'errored']);

/** Parses the body of the adapter's `maxonTestVerdict` event, or returns undefined if malformed. */
export function parseMaxonTestVerdict(body: unknown): MaxonTestVerdict | undefined {
	if (!isObject(body) || typeof body.verdict !== 'string') return undefined;
	return KnownTestVerdicts.has(body.verdict) ? body.verdict as MaxonTestVerdict : undefined;
}

export function isProgramSource(filePath: string): boolean {
	return filePath.endsWith('.maxon');
}

export function holdsProjectFile(directory: string): boolean {
	try {
		return fs.readdirSync(directory).some(name => name.endsWith('.maxproj'));
	} catch {
		return false;
	}
}
