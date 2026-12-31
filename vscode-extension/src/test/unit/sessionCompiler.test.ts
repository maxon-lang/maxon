import * as assert from 'assert';
import { Cancellation } from '../../compilerProcess';
import { CompilerRequestMethod, ListProjectsMethod, requestHeldState, requestSessionCompiler, ServerRequester, specTestProgram } from '../../sessionCompiler';

const COMPILER = '/home/me/maxon/maxon-bin/.maxon/maxon';
const CHECKOUT = '/home/me/maxon';
const DEVELOPMENT = '/home/me/maxon/maxon-bin/.maxon/maxon-dev';
const UnbuiltDevelopment = 'The spec tests are run by maxon-dev: build it with `gate build --dev`.';
const ShortBoundMs = 50;

class AnsweringServer implements ServerRequester {
	readonly asked: string[] = [];

	constructor(private readonly answer: unknown) { }

	async sendRequest<R>(method: string): Promise<R> {
		this.asked.push(method);
		return this.answer as R;
	}
}

class SilentServer implements ServerRequester {
	token: Cancellation | undefined;

	sendRequest<R>(_method: string, given: Cancellation): Promise<R> {
		this.token = given;
		return new Promise<R>(() => { });
	}
}

suite('requestSessionCompiler', () => {
	test('it sends maxon/compiler once, with no params, and returns the path, the checkout and its maxon-dev', async () => {
		const server = new AnsweringServer({ path: COMPILER, checkout: CHECKOUT, development: DEVELOPMENT });

		assert.deepStrictEqual(await requestSessionCompiler(server), { path: COMPILER, checkout: CHECKOUT, development: DEVELOPMENT });
		assert.deepStrictEqual(server.asked, [CompilerRequestMethod]);
		assert.strictEqual(CompilerRequestMethod, 'maxon/compiler');
	});

	test('a session routed for no checkout answers a null checkout and no maxon-dev, which are kept null', async () => {
		const answer = await requestSessionCompiler(new AnsweringServer({ path: COMPILER, checkout: null, development: null }));

		assert.deepStrictEqual(answer, { path: COMPILER, checkout: null, development: null });
	});

	test('the spec tests are run by the maxon-dev the answer names, never by the compiler of the session', () => {
		const session = { path: COMPILER, checkout: CHECKOUT, development: DEVELOPMENT };

		assert.strictEqual(specTestProgram(session, () => true), DEVELOPMENT);
	});

	test('with no maxon-dev named, or none built where it is named, the spec tests say how to build it', () => {
		const unbuilt = { path: COMPILER, checkout: CHECKOUT, development: DEVELOPMENT };
		const none = { path: COMPILER, checkout: null, development: null };

		assert.throws(() => specTestProgram(unbuilt, () => false), (error: Error) => error.message === UnbuiltDevelopment);
		assert.throws(() => specTestProgram(none, () => true), (error: Error) => error.message === UnbuiltDevelopment);
	});

	test('an answer without a compiler path is refused, naming the answer', async () => {
		for (const answer of [null, 'maxon', {}, { checkout: null }, { path: '', checkout: null }, { path: 7, checkout: null }]) {
			await assert.rejects(
				requestSessionCompiler(new AnsweringServer(answer)),
				(error: Error) => error.message.startsWith('maxon/compiler answered') && error.message.includes(JSON.stringify(answer)),
				`the answer ${JSON.stringify(answer)} was taken`
			);
		}
	});

	test('a checkout that is neither null nor a path is refused, an absent one included', async () => {
		for (const answer of [{ path: COMPILER, development: null }, { path: COMPILER, checkout: '', development: null }, { path: COMPILER, checkout: false, development: null }]) {
			await assert.rejects(
				requestSessionCompiler(new AnsweringServer(answer)),
				/a checkout that is neither null nor a path/,
				`the answer ${JSON.stringify(answer)} was taken`
			);
		}
	});

	test('a maxon-dev that is neither null nor a path is refused, an absent one included', async () => {
		for (const answer of [{ path: COMPILER, checkout: CHECKOUT }, { path: COMPILER, checkout: CHECKOUT, development: '' }, { path: COMPILER, checkout: CHECKOUT, development: 7 }]) {
			await assert.rejects(
				requestSessionCompiler(new AnsweringServer(answer)),
				/a maxon-dev that is neither null nor a path/,
				`the answer ${JSON.stringify(answer)} was taken`
			);
		}
	});

	test('a request the server never answers fails at its bound, naming it, with the request cancelled', async () => {
		const silent = new SilentServer();

		await assert.rejects(requestSessionCompiler(silent, ShortBoundMs), (error: Error) => error.message === 'the language server did not answer maxon/compiler within 0.05 s');
		assert.strictEqual(silent.token?.isCancellationRequested, true);
	});

	test('maxon/listProjects is asked with no params and the same bound, which names it', async () => {
		const answer = { projects: [] };
		const server = new AnsweringServer(answer);
		assert.deepStrictEqual(await requestHeldState(server, ListProjectsMethod, ShortBoundMs), answer);
		assert.deepStrictEqual(server.asked, [ListProjectsMethod]);

		const silent = new SilentServer();
		await assert.rejects(requestHeldState(silent, ListProjectsMethod, ShortBoundMs), (error: Error) => error.message === 'the language server did not answer maxon/listProjects within 0.05 s');
		assert.strictEqual(silent.token?.isCancellationRequested, true);
	});

	test('a request the server fails is passed on, not answered for it', async () => {
		const failing: ServerRequester = { sendRequest: async () => { throw new Error('Client is not running'); } };

		await assert.rejects(requestSessionCompiler(failing), /Client is not running/);
	});
});
