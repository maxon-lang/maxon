import { execFile } from 'child_process';
import { promisify } from 'util';

const execFileAsync = promisify(execFile);

const ProcessListBufferBytes = 64 * 1024 * 1024;
const WindowsListScript = [
	'[Console]::OutputEncoding = [System.Text.Encoding]::UTF8',
	'ConvertTo-Json -Compress -InputObject @(Get-CimInstance Win32_Process | ForEach-Object { @{ pid = [int]$_.ProcessId; parentPid = [int]$_.ParentProcessId; commandLine = [string]$_.CommandLine } })'
].join('; ');
const PosixListLine = /^\s*(\d+)\s+(\d+)(?:\s+(.*))?$/;

/** How long a listing of the processes may take while a tree is ended. */
const TreeListingBoundMs = 30_000;
/** How long the end of a Windows tree may take past its dump grace: the listing, then the end of each process. */
const WindowsTreeEndBoundMs = 60_000;
/** How long the end of a Windows tree waits for each ended process to be gone. */
const WindowsProcessGoneMs = 5_000;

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
	stderr?: string;
}

export function messageOf(failure: unknown): string {
	return failure instanceof Error ? failure.message : String(failure);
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

export interface TreeEnd {
	/** Whether the root is first asked for the dump of its runtime's state, and given dumpGraceMs to write it and exit. */
	askDump: boolean;
	dumpGraceMs: number;
	/** Settles when the root has exited. */
	rootExited: Promise<void>;
}

/**
 * Ends the root and every process below it. The tree is found before the root is asked for its dump, since a root that exits
 * by the dump leaves its children to no parent the walk could find them by.
 */
export function endProcessTree(root: number, end: TreeEnd): Promise<void> {
	return process.platform === 'win32' ? endWindowsTree(root, end) : endPosixTree(root, end);
}

function sleep(milliseconds: number): Promise<void> {
	return new Promise(resolve => setTimeout(resolve, milliseconds));
}

// A process stopped before the root is asked keeps its id until it is killed, so no id is another process's by then.
async function endPosixTree(root: number, end: TreeEnd): Promise<void> {
	const failures: string[] = [];
	const signal = (pid: number, name: NodeJS.Signals) => {
		try {
			process.kill(pid, name);
		} catch (error) {
			if ((error as NodeJS.ErrnoException).code !== 'ESRCH') failures.push(`${name} to ${pid}: ${messageOf(error)}`);
		}
	};

	let below: number[] = [];
	try {
		const records = await listProcesses(TreeListingBoundMs);
		const top = records.find(record => record.pid === root);
		below = top ? withDescendants([top], records, process.pid).map(record => record.pid).filter(pid => pid !== root) : [];
	} catch (error) {
		failures.push(`the processes below it could not be listed, so only its process group was ended: ${messageOf(error)}`);
	}

	for (const pid of below) signal(pid, 'SIGSTOP');

	if (end.askDump) {
		signal(root, 'SIGQUIT');
		await Promise.race([end.rootExited, sleep(end.dumpGraceMs)]);
	}

	// The root leads its own process group, which a process it started may have left.
	signal(-root, 'SIGKILL');
	for (const pid of [root, ...below.reverse()]) signal(pid, 'SIGKILL');

	if (failures.length > 0) throw new Error(failures.join('; '));
}

// The walk is the script's own, since only the process that holds a handle of each process it found can be sure its id is still
// that process's when the end comes; a child created before its parent names a parent whose id was reused.
function windowsTreeEndScript(root: number, end: TreeEnd): string {
	return [
		'$ErrorActionPreference = "Stop"',
		`$root = ${root}`,
		'$rows = @(Get-CimInstance Win32_Process | Select-Object ProcessId, ParentProcessId, CreationDate)',
		'$tree = [System.Collections.Generic.List[object]]::new()',
		'$seen = [System.Collections.Generic.HashSet[int]]::new()',
		'foreach ($row in $rows) { if ($row.ProcessId -eq $root) { $tree.Add($row); [void]$seen.Add($root) } }',
		'for ($i = 0; $i -lt $tree.Count; $i++) {',
		'  $parent = $tree[$i]',
		'  foreach ($row in $rows) {',
		'    if ($row.ParentProcessId -eq $parent.ProcessId -and $row.CreationDate -ge $parent.CreationDate -and $seen.Add([int]$row.ProcessId)) { $tree.Add($row) }',
		'  }',
		'}',
		'$held = [System.Collections.Generic.List[System.Diagnostics.Process]]::new()',
		'foreach ($row in $tree) { try { $p = [System.Diagnostics.Process]::GetProcessById([int]$row.ProcessId); [void]$p.Handle; $held.Add($p) } catch { } }',
		end.askDump
			? `if ($held.Count -gt 0 -and $held[0].Id -eq $root) { $ask = $null; if ([System.Threading.EventWaitHandle]::TryOpenExisting("Local\\maxon-dump-$root", [ref]$ask)) { [void]$ask.Set(); $ask.Dispose(); [void]$held[0].WaitForExit(${end.dumpGraceMs}) } }`
			: '',
		'$held.Reverse()',
		'$failed = @()',
		'foreach ($p in $held) { try { if (-not $p.HasExited) { $p.Kill() } } catch { if (-not $p.HasExited) { $failed += "$($p.Id): $($_.Exception.Message)" } } }',
		`foreach ($p in $held) { if (-not $p.WaitForExit(${WindowsProcessGoneMs})) { $failed += "$($p.Id) still ran ${WindowsProcessGoneMs / 1000} s after it was ended" } }`,
		'if ($failed.Count -gt 0) { [Console]::Error.WriteLine(($failed -join "; ")); exit 1 }'
	].join('\n');
}

async function endWindowsTree(root: number, end: TreeEnd): Promise<void> {
	const boundMs = end.dumpGraceMs + WindowsTreeEndBoundMs;
	try {
		await execFileAsync('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', windowsTreeEndScript(root, end)], { timeout: boundMs, windowsHide: true });
	} catch (error) {
		const failure = error as ExecFailure;
		if (failure.killed) throw new Error(`ending it did not finish within ${boundMs / 1000} s`);
		throw new Error(failure.stderr?.trim() || failure.message);
	}
}
