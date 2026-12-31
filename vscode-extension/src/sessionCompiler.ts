import { Cancellation, seconds } from './compilerProcess';

export const CompilerRequestMethod = 'maxon/compiler';
export const ListProjectsMethod = 'maxon/listProjects';

/** Past this, a request the server answers from state it holds (`maxon/compiler`, `maxon/listProjects`) is cancelled and fails. */
export const HeldStateDeadlineMs = 30_000;

/** The compiler that answers the language server's session, the checkout it is routed for, and that checkout's maxon-dev. */
export interface SessionCompiler {
	path: string;
	checkout: string | null;
	development: string | null;
}

const UnbuiltDevelopmentMessage = 'The spec tests are run by maxon-dev: build it with `gate build --dev`.';

/** The program that lists and runs the spec tests of the session's checkout. It throws where that maxon-dev is not built. */
export function specTestProgram(session: SessionCompiler, exists: (file: string) => boolean): string {
	if (session.development === null || !exists(session.development)) {
		throw new Error(UnbuiltDevelopmentMessage);
	}

	return session.development;
}

/** The session's compiler, or undefined when no compiler was found to start a session with. */
export type SessionCompilerSource = () => Promise<SessionCompiler | undefined>;

export interface ServerRequester {
	sendRequest<R>(method: string, token: Cancellation): Promise<R>;
}

class CancellationSource implements Cancellation {
	isCancellationRequested = false;
	private readonly listeners = new Set<() => void>();

	onCancellationRequested(listener: () => void): { dispose(): void; } {
		this.listeners.add(listener);
		return { dispose: () => this.listeners.delete(listener) };
	}

	cancel(): void {
		this.isCancellationRequested = true;
		for (const listener of this.listeners) listener();
	}
}

/**
 * The answer to a request, with no params, that the server answers from state it already holds, so a wait past the bound is
 * a server that cannot answer: the request is cancelled and fails naming it.
 */
export async function requestHeldState<R>(client: ServerRequester, method: string, deadlineMs = HeldStateDeadlineMs): Promise<R> {
	const cancellation = new CancellationSource();
	let deadline: NodeJS.Timeout | undefined;
	// The bound rejects before the request is cancelled, so its reason, not the cancelled request's, is the answer.
	const bound = new Promise<never>((_, reject) => {
		deadline = setTimeout(() => {
			reject(new Error(`the language server did not answer ${method} within ${seconds(deadlineMs)}`));
			cancellation.cancel();
		}, deadlineMs);
	});

	try {
		return await Promise.race([client.sendRequest<R>(method, cancellation), bound]);
	} finally {
		clearTimeout(deadline);
	}
}

// The one place the extension learns which compiler runs `maxon test` and which maxon-dev runs `maxon-dev spec-test`:
// the server decides both once, at `initialize`, so no copy of that decision is kept here.
export async function requestSessionCompiler(client: ServerRequester, deadlineMs = HeldStateDeadlineMs): Promise<SessionCompiler> {
	return parseSessionCompiler(await requestHeldState<unknown>(client, CompilerRequestMethod, deadlineMs));
}

export function parseSessionCompiler(answer: unknown): SessionCompiler {
	if (typeof answer !== 'object' || answer === null) {
		throw new Error(`${CompilerRequestMethod} answered ${JSON.stringify(answer)}, not an object`);
	}

	const { path, checkout, development } = answer as { path?: unknown; checkout?: unknown; development?: unknown; };
	if (typeof path !== 'string' || path === '') {
		throw new Error(`${CompilerRequestMethod} answered no compiler path: ${JSON.stringify(answer)}`);
	}

	if (checkout !== null && (typeof checkout !== 'string' || checkout === '')) {
		throw new Error(`${CompilerRequestMethod} answered a checkout that is neither null nor a path: ${JSON.stringify(answer)}`);
	}

	if (development !== null && (typeof development !== 'string' || development === '')) {
		throw new Error(`${CompilerRequestMethod} answered a maxon-dev that is neither null nor a path: ${JSON.stringify(answer)}`);
	}

	return { path, checkout, development };
}
