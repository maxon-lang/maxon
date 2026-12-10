import * as path from 'path';

// The checks every JSON document the compiler prints for the extension shares; each document's own
// parser is beside the controller that reads it.

export function isObject(value: unknown): value is Record<string, unknown> {
	return typeof value === 'object' && value !== null && !Array.isArray(value);
}

/** A one-based line number, as the compiler's documents give each line. */
export function isLineNumber(value: unknown): value is number {
	return typeof value === 'number' && Number.isInteger(value) && value >= 1;
}

/** The document `command` printed on stdout, as an object. Throws on anything else. */
export function parseDocumentObject(stdout: string, command: string): Record<string, unknown> {
	const parsed: unknown = JSON.parse(stdout.trim());
	if (!isObject(parsed)) throw new Error(`${command} printed JSON that is not an object`);
	return parsed;
}

/** The document's absolute `root`. Throws when it has none. */
export function absoluteRoot(parsed: Record<string, unknown>, command: string): string {
	if (typeof parsed.root !== 'string' || !path.isAbsolute(parsed.root)) {
		throw new Error(`${command} printed JSON without an absolute "root": ${JSON.stringify(parsed.root)}`);
	}
	return parsed.root;
}
