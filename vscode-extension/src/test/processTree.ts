import { execFile } from 'child_process';
import * as fs from 'fs';
import { messageOf } from '../compilerProcess';
import { ListingBoundMs, listProcesses, ProcessLister, ProcessRecord, withDescendants } from './processes';

const PathNameCharacter = /[A-Za-z0-9._-]/;
const TrailingSeparators = /[\\/]+$/;
const ForwardSlashes = /\//g;

// The wait leaves its first listing the whole of ListingBoundMs.
export const DefaultReleaseTimeoutMs = ListingBoundMs + 60_000;
export const DefaultReleasePollMs = 250;

const SnapshotCommandBoundMs = 30_000;
const SnapshotBufferBytes = 16 * 1024 * 1024;
const SampleSeconds = '1';

/** What the processes still holding the directory were doing when the wait gave up, for the error it throws. */
export type HoldersSnapshot = (holders: ProcessRecord[], names: string[]) => Promise<string>;

export interface ReleaseOptions {
    list?: ProcessLister;
    timeoutMs?: number;
    pollMs?: number;
    snapshot?: HoldersSnapshot;
    /** Other names the snapshot lists the processes of: the editor's install, the compiler. */
    alsoNamed?: string[];
}

async function commandOutput(command: string, args: string[]): Promise<string> {
    return new Promise(resolve => {
        execFile(command, args, { maxBuffer: SnapshotBufferBytes, timeout: SnapshotCommandBoundMs }, (error, stdout, stderr) => {
            const said = `${stdout}${stderr}`.trimEnd();
            resolve(error ? `${said}\n(${command} failed: ${error.message})` : said);
        });
    });
}

/**
 * On Linux and macOS: every process whose command line names one of the names (the user-data directory, the editor's install,
 * the compiler), with its group, state and age, and for each holder the files, sockets and ports it has open and, on macOS, a
 * sample of its threads. A handler that outlives the run is kept by a client still alive or a connection still open, which
 * these name.
 */
export async function processSnapshot(holders: ProcessRecord[], names: string[]): Promise<string> {
    if (process.platform === 'win32') return '';

    const table = await commandOutput('ps', ['-axww', '-o', 'pid,ppid,pgid,stat,etime,command']);
    const [header, ...rows] = table.split('\n');
    const named = rows.filter(row => names.some(name => row.includes(name)));
    const parts = [`processes that name ${names.join(', ')}:\n${[header, ...named].join('\n')}`];

    for (const holder of holders) {
        parts.push(`lsof -p ${holder.pid}:\n${await commandOutput('lsof', ['-p', String(holder.pid)])}`);
        if (process.platform === 'darwin') {
            parts.push(`sample ${holder.pid} ${SampleSeconds}:\n${await commandOutput('sample', [String(holder.pid), SampleSeconds])}`);
        }
    }

    return parts.join('\n\n');
}


export function directoryNames(directory: string): string[] {
    return [...new Set([directory, fs.realpathSync.native(directory)])];
}

function spelledFor(text: string, platform: NodeJS.Platform): string {
    if (platform === 'win32') {
        return text.replace(ForwardSlashes, '\\').toLowerCase();
    }

    return text;
}

function commandLineNames(commandLine: string, names: string[]): boolean {
    for (const name of names) {
        let from = 0;
        for (;;) {
            const at = commandLine.indexOf(name, from);
            if (at < 0) {
                break;
            }

            const following = commandLine.charAt(at + name.length);
            if (following === '' || !PathNameCharacter.test(following)) {
                return true;
            }

            from = at + 1;
        }
    }

    return false;
}

export function holdersOf(directories: string[], processes: ProcessRecord[], ownPid: number, platform: NodeJS.Platform = process.platform): ProcessRecord[] {
    const names = directories.map(directory => spelledFor(directory.replace(TrailingSeparators, ''), platform));
    const named = processes.filter(candidate => candidate.pid !== ownPid && commandLineNames(spelledFor(candidate.commandLine, platform), names));

    return withDescendants(named, processes, ownPid);
}

function listing(holders: ProcessRecord[]): string {
    return holders.map(holder => `${holder.pid}: ${holder.commandLine}`).join('\n');
}

function sleep(milliseconds: number): Promise<void> {
    return new Promise(resolve => setTimeout(resolve, milliseconds));
}

// Each listing is given only the time that is left, so a listing that hangs cannot carry the wait past
// `timeoutMs`.
export async function waitForHoldersToExit(directory: string, options: ReleaseOptions = {}): Promise<void> {
    const list = options.list ?? listProcesses;
    const timeoutMs = options.timeoutMs ?? DefaultReleaseTimeoutMs;
    const pollMs = options.pollMs ?? DefaultReleasePollMs;
    const snapshot = options.snapshot ?? processSnapshot;
    const names = directoryNames(directory);
    const deadline = Date.now() + timeoutMs;
    let lastHolders: ProcessRecord[] = [];

    for (;;) {
        const remaining = deadline - Date.now();
        if (remaining <= 0) {
            const taken = await snapshot(lastHolders, [...names, ...(options.alsoNamed ?? [])]);
            throw new Error(`${lastHolders.length} process(es) still run against ${directory} ${timeoutMs} ms after the test run ended:\n${listing(lastHolders)}${taken ? `\n\n${taken}` : ''}`);
        }

        lastHolders = holdersOf(names, await list(remaining), process.pid);
        if (lastHolders.length === 0) {
            return;
        }

        await sleep(Math.min(pollMs, Math.max(deadline - Date.now(), 0)));
    }
}

// `runTests` resolves when the process it launched exits. On Windows that is a `cmd.exe` launcher that
// leaves before Code's helper processes, which still hold files under the user-data directory open, so
// removing the directory at once would collide with them. The directory is removed after every holder
// has exited, and also when one outlives the bound, which is then reported.
export async function removeWhenReleased(directory: string, options: ReleaseOptions = {}): Promise<void> {
    let waitFailure: unknown;
    try {
        await waitForHoldersToExit(directory, options);
    } catch (failure) {
        waitFailure = failure;
    }

    try {
        fs.rmSync(directory, { recursive: true, force: true });
    } catch (removeFailure) {
        if (waitFailure === undefined) {
            throw removeFailure;
        }

        throw new Error(`${messageOf(waitFailure)}\nRemoving ${directory} also failed: ${messageOf(removeFailure)}`);
    }

    if (waitFailure !== undefined) {
        throw waitFailure;
    }
}
