import * as fs from 'fs';
import * as os from 'os';
import * as path from 'path';
import { runTests } from '@vscode/test-electron';
import { cacheDirectory, vsCodeExecutable } from '../../scripts/vscodeCache';
import { fixturesDirectory } from './fixturesDirectory';
import { listProcesses, ListingBoundMs } from './processes';
import { removeWhenReleased } from './processTree';

const PinnedCompilerVariable = 'MAXON_E2E_COMPILER';
const ServerPathSetting = 'maxon.serverPath';
const RunDeadlineSetting = 'maxon.testExplorer.runDeadlineSeconds';
const RunDeadlineSeconds = 90;
const WorkspaceFileName = 'maxon-e2e.code-workspace';

async function main() {
    try {
        const extensionDevelopmentPath = path.resolve(__dirname, '../../');

        const extensionTestsPath = path.resolve(__dirname, './suite/index');

        const workspacePath = path.resolve(__dirname, '../../../');

        // The compiler under test is named, never searched for, and pinned through `maxon.serverPath`
        // in a throwaway user-data directory, which outranks `PATH` and the install directory.
        const pinnedCompiler = process.env[PinnedCompilerVariable];
        if (!pinnedCompiler) {
            console.error(`${PinnedCompilerVariable} is not set. The end-to-end suite drives the language server, which IS the compiler: set it to the compiler under test, such as this checkout's maxon-bin/.maxon/maxon (tools/gate.sh build --dev or tools\\gate.ps1 build --dev builds it, with the maxon-dev that the suite's spec tests run).`);
            process.exit(1);
        }

        const compiler = path.resolve(pinnedCompiler);
        if (!fs.existsSync(compiler)) {
            console.error(`${PinnedCompilerVariable} names ${compiler}, which does not exist.`);
            process.exit(1);
        }

        console.log(`The end-to-end suite runs against ${compiler}`);

        const vscodeExecutablePath = await vsCodeExecutable(extensionDevelopmentPath);

        // A VS Code launched from inside another must not inherit its Electron variables:
        // `ELECTRON_RUN_AS_NODE=1` makes the test build run the workspace path as a script and
        // fail with `Cannot find module`, and the `VSCODE_*` variables point it at its parent's
        // sockets and caches.
        const inheritedEditorEnv: Record<string, undefined> = { ELECTRON_RUN_AS_NODE: undefined };
        for (const name of Object.keys(process.env)) {
            if (name.startsWith('VSCODE_')) {
                inheritedEditorEnv[name] = undefined;
            }
        }

        const userDataDir = fs.mkdtempSync(path.join(os.tmpdir(), 'maxon-e2e-user-data-'));
        fs.mkdirSync(path.join(userDataDir, 'User'));
        fs.writeFileSync(path.join(userDataDir, 'User', 'settings.json'), JSON.stringify({ [ServerPathSetting]: compiler }));

        // The checkout is the first folder, which the language server routes the session by. The fixtures
        // are a second, because the Test Explorer lists each folder through the compiler, and the checkout's
        // listing skips them.
        // A run's bound is below the cases' RunDeadlineMs, so a run that cannot finish fails with its compiler's dump.
        const workspaceFile = path.join(userDataDir, WorkspaceFileName);
        fs.writeFileSync(workspaceFile, JSON.stringify({
            folders: [{ path: workspacePath }, { path: fixturesDirectory(workspacePath) }],
            settings: { [RunDeadlineSetting]: RunDeadlineSeconds }
        }));

        let runFailure: unknown;
        try {
            await runTests({
                vscodeExecutablePath,
                extensionDevelopmentPath,
                extensionTestsPath,
                extensionTestsEnv: inheritedEditorEnv,
                launchArgs: [
                    workspaceFile,
                    '--disable-extensions',
                    `--user-data-dir=${userDataDir}`
                ]
            });
        } catch (err) {
            runFailure = err;
            console.error('The end-to-end run failed');
            console.error(err);
        }

        await removeWhenReleased(userDataDir, { alsoNamed: [cacheDirectory(), compiler] });

        // A test editor or compiler still running here was left by the run's shutdown, or by the extension.
        // The editor is known by this run's user-data directory: its install is every run's.
        const left = (await listProcesses(ListingBoundMs)).filter(entry => entry.pid !== process.pid && [userDataDir, compiler].some(name => entry.commandLine.includes(name)));
        for (const entry of left) {
            console.error(`Still running after the run: ${entry.pid} (parent ${entry.parentPid}): ${entry.commandLine}`);
        }

        // The exit is explicit on success too: a program that vsCodeExecutable left running would else keep this process alive.
        process.exit(runFailure === undefined ? 0 : 1);
    } catch (err) {
        console.error('Failed to run tests');
        console.error(err);
        process.exit(1);
    }
}

main();
