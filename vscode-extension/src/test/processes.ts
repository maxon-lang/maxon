import { execFile } from 'child_process';
import { promisify } from 'util';

const execFileAsync = promisify(execFile);

// The first PowerShell of a fresh machine reads its files from a cold disk, which takes several seconds and up to half a minute; a listing past this has hung.
export const ListingBoundMs = 120_000;

const ProcessListBufferBytes = 64 * 1024 * 1024;
const WindowsListScript = [
	'[Console]::OutputEncoding = [System.Text.Encoding]::UTF8',
	'ConvertTo-Json -Compress -InputObject @(Get-CimInstance Win32_Process | ForEach-Object { @{ pid = [int]$_.ProcessId; parentPid = [int]$_.ParentProcessId; commandLine = [string]$_.CommandLine } })'
].join('; ');
const PosixListLine = /^\s*(\d+)\s+(\d+)(?:\s+(.*))?$/;

export interface ProcessRecord {
	pid: number;
	parentPid: number;
	commandLine: string;
}

export type ProcessLister = (timeoutMs: number) => Promise<ProcessRecord[]>;

interface WindowsProcessRow {
	pid: number;
	parentPid: number;
	commandLine: string | null;
}

interface ExecFailure extends Error {
	killed?: boolean;
}

/** Runs one listing command and enforces the budget on it; exported so a test can hold the command and leave the budget to this code. */
export async function runLister(command: string, args: string[], timeoutMs: number): Promise<string> {
	try {
		const { stdout } = await execFileAsync(command, args, { maxBuffer: ProcessListBufferBytes, timeout: timeoutMs });

		return stdout;
	} catch (error) {
		if ((error as ExecFailure).killed) {
			throw new Error(`Listing the running processes with ${command} did not finish within ${timeoutMs} ms`);
		}

		throw error;
	}
}

export async function listProcesses(timeoutMs: number): Promise<ProcessRecord[]> {
	if (process.platform === 'win32') {
		const stdout = await runLister('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', WindowsListScript], timeoutMs);
		const rows = JSON.parse(stdout) as WindowsProcessRow[];

		return rows.map(row => ({ pid: row.pid, parentPid: row.parentPid, commandLine: row.commandLine ?? '' }));
	}

	return parsePsListing(await runLister('ps', ['-axww', '-o', 'pid=,ppid=,args='], timeoutMs));
}

export function parsePsListing(listing: string): ProcessRecord[] {
	const records: ProcessRecord[] = [];
	for (const line of listing.split('\n')) {
		const parts = PosixListLine.exec(line);
		if (parts) {
			records.push({ pid: Number(parts[1]), parentPid: Number(parts[2]), commandLine: parts[3] ?? '' });
		}
	}

	return records;
}

/** The seeds and every process below one of them, as each names its parent, the excluded process and those below it left out; parents come before their children. */
export function withDescendants(seeds: ProcessRecord[], processes: ProcessRecord[], excludedPid: number): ProcessRecord[] {
	const found = new Map<number, ProcessRecord>(seeds.map(seed => [seed.pid, seed]));
	let grew = true;
	while (grew) {
		grew = false;
		for (const candidate of processes) {
			if (candidate.pid !== excludedPid && !found.has(candidate.pid) && found.has(candidate.parentPid)) {
				found.set(candidate.pid, candidate);
				grew = true;
			}
		}
	}

	return [...found.values()];
}
