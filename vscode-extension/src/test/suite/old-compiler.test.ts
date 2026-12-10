import * as assert from 'assert';
import * as cp from 'child_process';
import * as path from 'path';
import * as vscode from 'vscode';
import { State, type LanguageClient } from 'vscode-languageclient/node';
import { isExecutableFile, noLanguageServerMessage } from '../../compilerLocator';
import { activateMaxonExtension, stageProject } from './fixtures';

interface ExtensionApi {
    getClient(): LanguageClient | undefined;
    serverProblem(): string | undefined;
}

const ServerPathSetting = 'serverPath';
const PollMs = 250;

async function until<T>(what: string, deadlineMs: number, probe: () => T | undefined): Promise<T> {
    const started = Date.now();

    while (Date.now() - started < deadlineMs) {
        const found = probe();
        if (found !== undefined) {
            return found;
        }
        await new Promise(resolve => setTimeout(resolve, PollMs));
    }

    throw new Error(`waited ${deadlineMs} ms for ${what}`);
}

function build(compiler: string, source: string): Promise<void> {
    return new Promise((resolve, reject) => {
        cp.execFile(compiler, ['build', source], (error, stdout, stderr) => {
            if (error) {
                reject(new Error(`${compiler} build ${source} failed: ${error.message}\n${stdout}${stderr}`));
                return;
            }
            resolve();
        });
    });
}

/**
 * A compiler that refuses `maxon lsp`, as every release before it does: a program that exits at once,
 * without reading a message. The extension says so once, names it, and starts no other compiler.
 */
suite('A compiler without a language server', () => {
    const deadlineMs = 90000;

    test('is named in one message, and the server stays stopped until the setting names a compiler that has one', async function () {
        this.timeout(deadlineMs * 3);

        const ext = await activateMaxonExtension();
        const api = ext.exports as ExtensionApi;
        const maxon = vscode.workspace.getConfiguration('maxon');
        const pinned = maxon.get<string>(ServerPathSetting);
        assert.ok(pinned, 'the suite runs with maxon.serverPath pinned to the compiler under test');

        const dir = stageProject('old-compiler', { 'refuses.maxon': "function main() returns ExitCode\n\treturn 1\nend 'main'\n" });
        await build(pinned, path.join(dir, 'refuses.maxon'));
        const refusing = path.join(dir, process.platform === 'win32' ? 'refuses.exe' : 'refuses');
        assert.ok(await isExecutableFile(refusing), `building the refusing compiler made no ${refusing}`);

        try {
            await maxon.update(ServerPathSetting, refusing, vscode.ConfigurationTarget.Global);

            const problem = await until('the extension to say the compiler has no language server', deadlineMs, () => api.serverProblem());
            assert.strictEqual(problem, noLanguageServerMessage(refusing));
            assert.strictEqual(api.getClient()?.state, State.Stopped, 'a client is running after its compiler refused maxon lsp');
        } finally {
            await maxon.update(ServerPathSetting, pinned, vscode.ConfigurationTarget.Global);
        }

        await until('the language server to run on the compiler under test again', deadlineMs, () =>
            api.getClient()?.state === State.Running && api.serverProblem() === undefined ? true : undefined
        );
    });
});
