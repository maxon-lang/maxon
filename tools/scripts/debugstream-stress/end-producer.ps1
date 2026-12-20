# Runs a monitor over a producer, ends the producer while it writes, and says whether the monitor ended: exit 0 if it did, 1 if no
# producer was there to end, 2 if the monitor still ran at the timeout. The monitor is started here because its handle keeps its id from
# another process, and because the producer ends by itself sooner than a PowerShell started after it would look.
#
# A process of a parent that is gone lists that parent's id, which the monitor may have been given, so the producer is the child whose
# image is the one this harness built, read through the handle that it is ended by.
param(
	[Parameter(Mandatory)][string]$Maxon,
	[Parameter(Mandatory)][string]$Image,
	[Parameter(Mandatory)][string]$Trace,
	[Parameter(Mandatory)][string]$Summary,
	[Parameter(Mandatory)][int]$TimeoutSeconds
)

$ErrorActionPreference = 'Stop'
# How long the producer writes before it is ended: past its start, and well short of its end.
$WritingMs = 400

function Find-Producer([int]$MonitorId) {
	foreach ($row in Get-CimInstance Win32_Process -Filter "ParentProcessId = $MonitorId") {
		$process = Get-Process -Id $row.ProcessId -ErrorAction SilentlyContinue
		if (-not $process) { continue }
		$null = $process.Handle
		if ($process.Path -eq $Image) { return $process }
	}
}

# The first query loads the CIM module, which would otherwise cost the producer's whole run.
$null = Find-Producer $PID

$monitor = Start-Process $Maxon -ArgumentList 'monitor', '--filter=log', "`"$Image`"" -NoNewWindow -PassThru `
	-RedirectStandardOutput $Trace -RedirectStandardError $Summary
$null = $monitor.Handle
do { $producer = Find-Producer $monitor.Id } until ($producer -or $monitor.HasExited)
if (-not $producer) {
	"the monitor ended with $($monitor.ExitCode) and no child that runs $Image was seen"
	exit 1
}

Start-Sleep -Milliseconds $WritingMs
if ($producer.HasExited) {
	"the producer ended by itself before it could be ended"
	$null = $monitor.WaitForExit($TimeoutSeconds * 1000)
	if (-not $monitor.HasExited) { $monitor.Kill() }
	exit 1
}
$producer.Kill()

if (-not $monitor.WaitForExit($TimeoutSeconds * 1000)) {
	$monitor.Kill()
	"the monitor still ran ${TimeoutSeconds}s after the producer was ended"
	exit 2
}
"monitor exit=$($monitor.ExitCode) after its producer $($producer.Id) was ended"
exit 0
