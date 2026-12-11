import * as assert from 'assert';
import * as cp from 'child_process';
import * as path from 'path';
import * as vscode from 'vscode';
import { State, type LanguageClient } from 'vscode-languageclient/node';
import { isExecutableFile } from '../../compilerLocator';
import { activateMaxonExtension, stageProject } from './fixtures';

export const ServerPathSetting = 'serverPath';
const PollMs = 250;

/** A compiler that refuses `maxon lsp`, as every release before it does: it exits at once, without reading a message. */
export const RefusesSource = "function main() returns ExitCode\n\treturn 1\nend 'main'\n";

/** A server that reads the client's first message, `initialize`, whole, and exits without answering it. */
export const ReadsThenEndsSource = "function main() returns ExitCode\n\tvar input = Console.stdin()\n\t_ = try input.readContentLengthFrame() otherwise return 2\n\treturn 1\nend 'main'\n";

/** A client stays stopped after its server ended before answering: by the close, or by the failed start when the write failed first. */
export function assertStopped(client: LanguageClient | undefined): void {
    assert.ok(client, 'the extension has no client');
    assert.ok(
        client.state === State.Stopped || client.state === State.StartFailed,
        `the client is ${State[client.state]} after its server ended before answering initialize`
    );
}

export async function until<T>(what: string, deadlineMs: number, probe: () => T | undefined): Promise<T> {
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

/** The compiler under test, which the suite pins through `maxon.serverPath`. */
export async function pinnedCompiler(): Promise<string> {
    await activateMaxonExtension();
    const pinned = vscode.workspace.getConfiguration('maxon').get<string>(ServerPathSetting);
    assert.ok(pinned, 'the suite runs with maxon.serverPath pinned to the compiler under test');
    return pinned;
}

/** Builds `source` with the compiler under test into a program of its own, and names it. */
export async function buildFakeServer(name: string, source: string): Promise<string> {
    const compiler = await pinnedCompiler();
    const dir = stageProject(name, { [`${name}.maxon`]: source });
    const sourcePath = path.join(dir, `${name}.maxon`);

    await new Promise<void>((resolve, reject) => {
        cp.execFile(compiler, ['build', sourcePath], (error, stdout, stderr) => {
            if (error) {
                reject(new Error(`${compiler} build ${sourcePath} failed: ${error.message}\n${stdout}${stderr}`));
                return;
            }
            resolve();
        });
    });

    const program = path.join(dir, process.platform === 'win32' ? `${name}.exe` : name);
    assert.ok(await isExecutableFile(program), `building ${sourcePath} made no ${program}`);
    return program;
}

/**
 * The rejections no handler took while it watched: the test host's own handler only logs them.
 * `stop` waits a turn of the event loop first, so a rejection of the last turn it watched is reported.
 */
export function watchUnhandledRejections(): { stop(): Promise<unknown[]> } {
    const seen: unknown[] = [];
    const listener = (reason: unknown) => { seen.push(reason); };
    process.on('unhandledRejection', listener);

    return {
        async stop() {
            await new Promise(resolve => setImmediate(resolve));
            process.off('unhandledRejection', listener);
            return seen;
        }
    };
}

export function describeRejections(reasons: unknown[]): string {
    return reasons.map(reason => reason instanceof Error ? reason.stack ?? reason.message : String(reason)).join('\n');
}
