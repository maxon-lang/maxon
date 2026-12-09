# Prints the path of Git for Windows' bash, which runs the tools' shell scripts: the bash that PATH finds first may be WSL's,
# which would run them as Linux. PATH holds the installation's cmd\ from a Windows shell and its mingw64\bin\ from Git Bash, so
# bin\bash.exe is looked for above git.exe.
$gitCommand = Get-Command git -ErrorAction SilentlyContinue
if (-not $gitCommand) {
	throw 'git was not found on PATH: install Git for Windows'
}
for ($dir = Split-Path $gitCommand.Source; $dir; $dir = Split-Path $dir) {
	$candidate = Join-Path $dir 'bin\bash.exe'
	if (Test-Path -LiteralPath $candidate) {
		$candidate
		exit 0
	}
}
throw "git was found at $($gitCommand.Source), but no bin\bash.exe is above it: install Git for Windows"
