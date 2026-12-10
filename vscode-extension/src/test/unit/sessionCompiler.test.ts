import * as assert from 'assert';
import { CompilerRequester, CompilerRequestMethod, requestSessionCompiler } from '../../sessionCompiler';

const COMPILER = '/home/me/maxon/maxon-bin/.maxon/maxon';
const CHECKOUT = '/home/me/maxon';

class AnsweringServer implements CompilerRequester {
	readonly asked: string[] = [];

	constructor(private readonly answer: unknown) { }

	async sendRequest<R>(method: string): Promise<R> {
		this.asked.push(method);
		return this.answer as R;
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

	test('a request the server fails is passed on, not answered for it', async () => {
		const failing: CompilerRequester = { sendRequest: async () => { throw new Error('Client is not running'); } };

		await assert.rejects(requestSessionCompiler(failing), /Client is not running/);
	});
});
