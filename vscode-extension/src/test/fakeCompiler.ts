import { spawn } from 'child_process';
import { ChildLauncher, CompilerGraces, DefaultGraces, ExitOnStdinEofFlag } from '../compilerProcess';
import { HeldDeadline } from './heldDeadline';

export const ArmedLine = 'armed';
export const AskedLine = 'asked';
export const InputEndedLine = 'input ended';
export const GrandchildPrefix = 'grandchild ';
export const DumpHeader = 'maxon: SIGQUIT: runtime state';
export const DumpLine = 'live: 1';
export const DumpFooter = 'maxon: SIGQUIT: end of runtime state';
export const UnendedLine = 'could not end the program';

export interface FakeBehaviour {
	/** The ask for the dump writes the dump after this many ms and exits; unset, the ask is noted by a line and nothing else. */
	dumpAfterMs?: number;
	/** The end of the child's input: unset, ignored; else the child ends its grandchild, says so, and exits with this code. */
	exitsOnInputEndWith?: number;
	/** The child starts a grandchild of a group of its own, which holds none of its output. */
	grandchild?: boolean;
}

/**
 * A compiler's program for node. It prints the armed line once the ask for the dump can reach it (SIGQUIT on Linux and macOS, its
 * named event on Windows, which a PowerShell child makes and waits on for it), and the asked line when it is asked.
 */
export function fakeCompilerSource(behaviour: FakeBehaviour): string {
	return [
		"const { spawn } = require('child_process');",
		`const behaviour = ${JSON.stringify(behaviour)};`,
		'const say = text => process.stdout.write(text + "\\n");',
		'let grandchild;',
		'if (behaviour.grandchild) {',
		"  grandchild = spawn(process.execPath, ['-e', 'setInterval(() => {}, 1000)'], { stdio: 'ignore', detached: true, windowsHide: true });",
		`  say('${GrandchildPrefix}' + grandchild.pid);`,
		'}',
		`const dump = () => { process.stderr.write(${JSON.stringify(`${DumpHeader}\n${DumpLine}\n${DumpFooter}\n`)}); process.exit(2); };`,
		`const asked = () => { say('${AskedLine}'); if (behaviour.dumpAfterMs !== undefined) setTimeout(dump, behaviour.dumpAfterMs); };`,
		"if (process.platform === 'win32') {",
		"  const script = `$e = New-Object System.Threading.EventWaitHandle($false, 'ManualReset', 'Local\\\\maxon-dump-${process.pid}'); '" + ArmedLine + "'; while (-not $e.WaitOne(500)) { if (-not (Get-Process -Id ${process.pid} -ErrorAction SilentlyContinue)) { exit } }; '" + AskedLine + "'`;",
		"  const waiter = spawn('powershell.exe', ['-NoProfile', '-NonInteractive', '-Command', script], { stdio: ['ignore', 'pipe', 'inherit'], windowsHide: true });",
		"  waiter.stdout.setEncoding('utf8');",
		`  waiter.stdout.on('data', text => { if (text.includes('${ArmedLine}')) say('${ArmedLine}'); if (text.includes('${AskedLine}')) asked(); });`,
		'} else {',
		"  process.on('SIGQUIT', asked);",
		`  say('${ArmedLine}');`,
		'}',
		'if (behaviour.exitsOnInputEndWith !== undefined) {',
		'  process.stdin.resume();',
		"  process.stdin.on('end', () => {",
		`    say('${InputEndedLine}');`,
		'    if (grandchild) process.kill(grandchild.pid);',
		`    if (behaviour.exitsOnInputEndWith === 7) process.stderr.write('${UnendedLine}\\n');`,
		'    process.exit(behaviour.exitsOnInputEndWith);',
		'  });',
		'}',
		'setInterval(() => {}, 1000);'
	].join('\n');
}

/** node refuses the flag that every compiler is started with, so a fake is started without it; each start's arguments are kept. */
export function launchWithoutFlag(started: string[][] = []): ChildLauncher {
	return (file, args, options) => {
		started.push(args);
		return spawn(file, args.filter(arg => arg !== ExitOnStdinEofFlag), options);
	};
}

export interface TestBounds {
	outputHeldMs?: number;
	dumpMs?: number;
	endMs?: number;
}

export function gracesWith(deadline: HeldDeadline, bounds: TestBounds = {}, launch: ChildLauncher = launchWithoutFlag()): CompilerGraces {
	return {
		outputHeldMs: bounds.outputHeldMs ?? DefaultGraces.outputHeldMs,
		dumpMs: bounds.dumpMs ?? DefaultGraces.dumpMs,
		endMs: bounds.endMs ?? DefaultGraces.endMs,
		deadlineClock: deadline.clock,
		launch
	};
}
