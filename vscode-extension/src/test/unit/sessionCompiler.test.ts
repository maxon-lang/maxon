import * as assert from 'assert';
import { Cancellation } from '../../compilerProcess';
import { CompilerRequestMethod, ListProjectsMethod, requestHeldState, requestSessionCompiler, ServerRequester } from '../../sessionCompiler';

const COMPILER = '/home/me/maxon/maxon-bin/.maxon/maxon';
const CHECKOUT = '/home/me/maxon';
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
	test('it sends maxon/compiler once, with no params, and returns the path and the checkout', async () => {
		const server = new AnsweringServer({ path: COMPILER, checkout: CHECKOUT });

		assert.deepStrictEqual(await requestSessionCompiler(server), { path: COMPILER, checkout: CHECKOUT });
		assert.deepStrictEqual(server.asked, [CompilerRequestMethod]);
		assert.strictEqual(CompilerRequestMethod, 'maxon/compiler');
	});

	test('a session routed for no checkout answers a null checkout, which is kept null', async () => {
		const answer = await requestSessionCompiler(new AnsweringServer({ path: COMPILER, checkout: null }));

		assert.deepStrictEqual(answer, { path: COMPILER, checkout: null });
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
		for (const answer of [{ path: COMPILER }, { path: COMPILER, checkout: '' }, { path: COMPILER, checkout: false }]) {
			await assert.rejects(
				requestSessionCompiler(new AnsweringServer(answer)),
				/a checkout that is neither null nor a path/,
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
