import * as assert from 'assert';
import * as fs from 'fs';
import * as net from 'net';
import * as os from 'os';
import * as path from 'path';
import { PassThrough } from 'stream';
import type { LanguageClientOptions, ServerOptions } from 'vscode-languageclient/node';
import { MaxonLanguageClient } from '../../languageClient';
import { assertStopped, buildFakeServer, describeRejections, ReadsThenEndsSource, until, watchUnhandledRejections } from './fakeServers';

const deadlineMs = 30000;

const clientOptions: LanguageClientOptions = { initializationFailedHandler: () => false };

type Step = 'start failed' | 'ended before answering';

interface Run {
    steps: Step[];
    startError: unknown;
    client: MaxonLanguageClient;
}

/** Starts a client on `serverOptions`, and records the failure of its start and each report of its end, in order. */
async function startUnanswered(serverOptions: ServerOptions): Promise<Run> {
    const client = new MaxonLanguageClient('maxonOrderTest', 'Maxon order test', serverOptions, clientOptions);
    const steps: Step[] = [];
    client.onEndedBeforeAnswering(() => steps.push('ended before answering'));

    let startError: unknown;
    try {
        await client.start();
    } catch (error) {
        startError = error;
        steps.push('start failed');
    }

    assert.ok(startError !== undefined, 'the client started on a server that never answered initialize');
    await until('the end to be reported', deadlineMs, () => steps.includes('ended before answering') ? true : undefined);
    return { steps, startError, client };
}

/**
 * A server's input that is closed before the client writes to it: the server side of a local connection,
 * destroyed once the client side is connected. The client side stays open for writing when it reads the end.
 */
async function inputClosedBeforeWriting(): Promise<{ input: net.Socket; dispose(): void }> {
    const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'maxon-closed-input-'));
    const where = process.platform === 'win32' ? `\\\\.\\pipe\\maxon-closed-input-${process.pid}-${path.basename(dir)}` : path.join(dir, 'input');

    const server = net.createServer();
    const accepted = new Promise<net.Socket>(resolve => server.once('connection', resolve));
    await new Promise<void>(resolve => server.listen(where, resolve));

    const input = net.connect({ path: where, allowHalfOpen: true });
    await new Promise<void>(resolve => input.once('connect', resolve));

    const serverSide = await accepted;
    const closed = new Promise<void>(resolve => serverSide.once('close', () => resolve()));
    serverSide.destroy();
    await closed;

    return {
        input,
        dispose() {
            input.destroy();
            server.close();
            fs.rmSync(dir, { recursive: true, force: true });
        }
    };
}

/**
 * The two orders a server that ends before answering `initialize` is seen in. Each is forced: the failed
 * write by a server whose input is closed before the client writes, and the close by a server that reads
 * `initialize` whole before it exits, so no write is left to fail. Either way the end is reported once,
 * the client stays stopped, and no rejection is left unhandled.
 */
suite('A language server that ends before it answers initialize', () => {
    test('when the write of initialize fails first, the end is reported once, after the start has failed', async function () {
        this.timeout(deadlineMs * 2);

        const rejections = watchUnhandledRejections();
        const closedInput = await inputClosedBeforeWriting();
        const output = new PassThrough();

        try {
            const run = await startUnanswered(() => Promise.resolve({ writer: closedInput.input, reader: output }));
            assert.deepStrictEqual(run.steps, ['start failed', 'ended before answering']);
            assert.match(String(run.startError), /EPIPE/, `the start failed for another reason than the failed write: ${run.startError}`);

            output.end();
            await until('the server output to close', deadlineMs, () => output.destroyed ? true : undefined);

            const unhandled = await rejections.stop();
            assert.deepStrictEqual(run.steps, ['start failed', 'ended before answering'], 'the end was reported again when the server output closed');
            assertStopped(run.client);
            assert.deepStrictEqual(unhandled, [], `rejections no handler took:\n${describeRejections(unhandled)}`);
        } finally {
            closedInput.dispose();
        }
    });

    test('when the connection closes first, the end is reported once, before the start fails', async function () {
        this.timeout(deadlineMs * 4);

        const server = await buildFakeServer('reads-then-ends', ReadsThenEndsSource);
        const rejections = watchUnhandledRejections();

        const run = await startUnanswered({ command: server, args: [] });
        assert.deepStrictEqual(run.steps, ['ended before answering', 'start failed']);

        const unhandled = await rejections.stop();
        assertStopped(run.client);
        assert.deepStrictEqual(unhandled, [], `rejections no handler took:\n${describeRejections(unhandled)}`);
    });
});
