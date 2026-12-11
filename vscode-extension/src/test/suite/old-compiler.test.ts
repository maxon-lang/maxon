import * as assert from 'assert';
import * as vscode from 'vscode';
import { State, type LanguageClient } from 'vscode-languageclient/node';
import { noLanguageServerMessage } from '../../compilerLocator';
import { activateMaxonExtension } from './fixtures';
import { assertStopped, buildFakeServer, describeRejections, pinnedCompiler, ReadsThenEndsSource, RefusesSource, ServerPathSetting, until, watchUnhandledRejections } from './fakeServers';

interface ExtensionApi {
    getClient(): LanguageClient | undefined;
    serverProblem(): string | undefined;
}


/**
 * A compiler without a language server: one that refuses `maxon lsp` and exits at once, and one that
 * reads `initialize` and exits without answering it. The extension says so once, names it, and starts
 * no other compiler.
 */
suite('A compiler without a language server', () => {
    const deadlineMs = 90000;

    const fakes: [string, string][] = [['refuses', RefusesSource], ['reads-then-ends', ReadsThenEndsSource]];
    for (const [name, source] of fakes) {
        test(`${name}: is named in one message, and the server stays stopped until the setting names a compiler that has one`, async function () {
            this.timeout(deadlineMs * 3);

            const api = (await activateMaxonExtension()).exports as ExtensionApi;
            const pinned = await pinnedCompiler();
            const fake = await buildFakeServer(name, source);
            const maxon = vscode.workspace.getConfiguration('maxon');
            const rejections = watchUnhandledRejections();

            try {
                await maxon.update(ServerPathSetting, fake, vscode.ConfigurationTarget.Global);

                const problem = await until('the extension to say the compiler has no language server', deadlineMs, () => api.serverProblem());
                assert.strictEqual(problem, noLanguageServerMessage(fake));
                assertStopped(api.getClient());
            } finally {
                await maxon.update(ServerPathSetting, pinned, vscode.ConfigurationTarget.Global);
            }

            await until('the language server to run on the compiler under test again', deadlineMs, () =>
                api.getClient()?.state === State.Running && api.serverProblem() === undefined ? true : undefined
            );

            const unhandled = await rejections.stop();
            assert.deepStrictEqual(unhandled, [], `rejections no handler took:\n${describeRejections(unhandled)}`);
        });
    }
});
