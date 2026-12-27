# The gate, tools/gate/ (tools/gate/README.md), started on Windows: every command of it, `.\tools\gate.ps1 <command> [arguments]`, as tools/gate.sh
# starts it on Linux and macOS. It has bin\gate.exe prepare itself (`gate prepare`, which builds it where its sources changed) and then runs it in the
# repository's root with the arguments, a path in them taken from where it was started (MAXON_LAUNCH_DIR). A bin\gate.exe that cannot prepare itself,
# one that is missing, crashes or knows no `prepare`, is replaced by the gate of the sources: the seed builds a starter, which runs `prepare --anew`.
# Standard output is the gate's alone, which a caller may read, and the script writes neither bin\gate.exe nor its stamp.
#
# A start of a prepared gate calls .NET types and the engine alone: a cmdlet loads its module, which costs more than the gate's own start.

# Before anything that loads a module from this path: PowerShell 7 gives a Windows PowerShell its own module path back only when it starts it
# itself, so one started by a program under PowerShell 7 would find that edition's modules first.
if ($PSVersionTable.PSEdition -eq 'Desktop') { $env:PSModulePath = "$env:SystemRoot\System32\WindowsPowerShell\v1.0\Modules" }
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetDirectoryName($PSScriptRoot)
$gate = "$root\bin\gate.exe"

# Runs the program in the root with no input and its standard output on standard error, and gives its exit code.
function Invoke-OnStandardError([string]$File, [string]$Arguments) {
	$start = [Diagnostics.ProcessStartInfo]::new($File, $Arguments)
	$start.UseShellExecute = $false
	$start.WorkingDirectory = $root
	$start.RedirectStandardInput = $true
	$start.RedirectStandardOutput = $true
	$process = [Diagnostics.Process]::Start($start)
	try {
		# The stream, not the writer over it, which writes a byte order mark as it closes where the console's encoding has one.
		$process.StandardInput.BaseStream.Close()
		$process.StandardOutput.BaseStream.CopyTo([Console]::OpenStandardError())
		$process.WaitForExit()
		return $process.ExitCode
	} finally {
		$process.Dispose()
	}
}

# Whether bin\gate.exe is there and of its sources, building itself where it can.
function Test-GatePrepared {
	if (-not [IO.File]::Exists($gate)) { return $false }
	try {
		return (Invoke-OnStandardError $gate 'prepare') -eq 0
	} catch [ComponentModel.Win32Exception] {
		[Console]::Error.WriteLine("tools/gate.ps1: $gate did not start: $($_.Exception.Message)")
		return $false
	}
}

# Builds a starter of the gate with the seed and has it build bin\gate.exe.
function Install-Gate {
	# The fetch prints the seed's compiler, and runs as a script of this process, which writes to this console.
	$standardOutput = [Console]::Out
	$printed = [IO.StringWriter]::new()
	[Console]::SetOut($printed)
	try { & "$PSScriptRoot\scripts\fetch-seed.ps1" -IfStale } finally { [Console]::SetOut($standardOutput) }
	if ($LASTEXITCODE -ne 0) { [Console]::Error.WriteLine("tools/gate.ps1: tools/scripts/fetch-seed.ps1 failed (exit $LASTEXITCODE)"); exit 1 }
	$seed = $printed.ToString().Trim().Replace('/', '\')

	# Its own directory, so that all the build leaves beside its output goes with it. Windows and WSL, which can run one checkout,
	# number their processes apart.
	$starter = ".bootstrap\gate-starter.exe.$PID"
	[void][IO.Directory]::CreateDirectory("$root\$starter")
	try {
		$seedFlags = -split [IO.File]::ReadAllText("$root\tools\gate\seed-build-flags")
		# The seed runs with the build cache off, for this run alone: a frozen compiler never reads or writes one (docs/COMPILER.md, "Build cache").
		$cacheRoot = $env:MAXON_RUN_CACHE_ROOT
		$env:MAXON_RUN_CACHE_ROOT = 'off'
		try { $code = Invoke-OnStandardError $seed "build tools/gate $seedFlags --output=$starter\gate.exe" } finally { $env:MAXON_RUN_CACHE_ROOT = $cacheRoot }
		if ($code -ne 0) {
			$record = "$seed.tag"
			$seedTag = if ([IO.File]::Exists($record)) { [IO.File]::ReadAllText($record).Trim() } else { 'none' }
			[Console]::Error.WriteLine("tools/gate.ps1: $seed build tools/gate failed (exit $code, seed $seedTag)")
			exit 1
		}
		$code = Invoke-OnStandardError "$root\$starter\gate.exe" 'prepare --anew'
		if ($code -ne 0) { exit $code }
	} finally {
		try {
			[IO.Directory]::Delete("$root\$starter", $true)
		} catch [IO.IOException], [UnauthorizedAccessException] {
			# Another program may hold the executable for a moment; the gate sweeps what stays once a day has passed.
			[Console]::Error.WriteLine("tools/gate.ps1: $starter was left: $($_.Exception.Message)")
		}
	}
}

# Get-LaunchWords are the words the gate was started with, as they were typed, each a string of its own: Windows PowerShell hands a
# native program a word of `-File` that starts with a dash and holds a space unquoted, unless it is copied. `pwsh -File` hands a script
# a word that starts with a dash and holds a colon in two, split at the colon and without it (`--table=C:\x` is `--table=C` and `\x`),
# so a script that the host started from its own command line reads its words from there, as the process was given them.
function Get-LaunchWords($bound) {
	$given = [Environment]::GetCommandLineArgs()
	$switchesOnly = $true
	for ($i = 1; $i -lt $given.Count; $i++) {
		$named = try { [IO.Path]::GetFullPath($given[$i]) -ieq $PSCommandPath } catch { $false }
		if ($named -and ($switchesOnly -or $given[$i - 1] -match '^[-/]f(i(l(e)?)?)?$')) {
			return @(for ($j = $i + 1; $j -lt $given.Count; $j++) { "$($given[$j])" })
		}
		if (-not $given[$i].StartsWith('-')) { $switchesOnly = $false }
	}
	# Started from a command, which reads a bare word with commas (--worker-counts=1,2 among the corpus arguments) as an array: each is given back as the one word it
	# was written as.
	return @(foreach ($arg in $bound) { if ($arg -is [array]) { $arg -join ',' } else { "$arg" } })
}

$env:MAXON_LAUNCH_DIR = $PWD.ProviderPath
$location = $ExecutionContext.SessionState.Path
$location.PushCurrentLocation('')
try {
	[void]$location.SetLocation([Management.Automation.WildcardPattern]::Escape($root))
	if (-not (Test-GatePrepared)) { Install-Gate }
	$words = @(Get-LaunchWords $args)
	# Windows PowerShell, and a PowerShell 7 that passes a native program its words the same way, drops an empty word unless it is
	# written as a pair of quotes.
	if ("$PSNativeCommandArgumentPassing" -in '', 'Legacy') { $words = @(foreach ($word in $words) { if ($word.Length -eq 0) { '""' } else { $word } }) }
	& $gate @words
	exit $LASTEXITCODE
} finally {
	[void]$location.PopLocation('')
}
