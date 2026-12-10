export const CompilerRequestMethod = 'maxon/compiler';

/** The compiler that answers the language server's session, and the checkout it is routed for. */
export interface SessionCompiler {
	path: string;
	checkout: string | null;
}

/** The session's compiler, or undefined when no compiler was found to start a session with. */
export type SessionCompilerSource = () => Promise<SessionCompiler | undefined>;

export interface CompilerRequester {
	sendRequest<R>(method: string): Promise<R>;
}

// The one place the extension learns which compiler runs `maxon test` and `maxon spec-test`: the
// server decides it once, at `initialize`, so no copy of that decision is kept here.
export async function requestSessionCompiler(client: CompilerRequester): Promise<SessionCompiler> {
	const answer = await client.sendRequest<unknown>(CompilerRequestMethod);
	return parseSessionCompiler(answer);
}

export function parseSessionCompiler(answer: unknown): SessionCompiler {
	if (typeof answer !== 'object' || answer === null) {
		throw new Error(`${CompilerRequestMethod} answered ${JSON.stringify(answer)}, not an object`);
	}

	const { path, checkout } = answer as { path?: unknown; checkout?: unknown; };
	if (typeof path !== 'string' || path === '') {
		throw new Error(`${CompilerRequestMethod} answered no compiler path: ${JSON.stringify(answer)}`);
	}

	if (checkout !== null && (typeof checkout !== 'string' || checkout === '')) {
		throw new Error(`${CompilerRequestMethod} answered a checkout that is neither null nor a path: ${JSON.stringify(answer)}`);
	}

	return { path, checkout };
}
