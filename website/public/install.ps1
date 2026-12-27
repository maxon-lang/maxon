# Install Maxon on Windows, from PowerShell:
#
#   irm https://maxon.dev/install.ps1 | iex
#
# From cmd.exe or another shell, which runs it in a PowerShell of its own:
#
#   powershell -c "irm https://maxon.dev/install.ps1 | iex"
#
# A specific release:
#
#   & ([scriptblock]::Create((irm https://maxon.dev/install.ps1))) -Version 0.1.1
#
# Downloads the Windows release for this machine from GitHub, checks it against the release's SHA256SUMS, and
# installs it into %USERPROFILE%\.maxon: the compiler in .maxon\bin, beside the release's stdlib\,
# runtime\, examples\ and docs\. Adds .maxon\bin to the user PATH and to
# the PATH of the session it runs in; no administrator rights are needed. Running it again installs the
# latest release, or says the install is current.
#
# A PowerShell started for it cannot change the PATH of the shell that started it, so in that case this
# prints the line that does, in that shell's own syntax.
#
# Parameters: -Version X.Y.Z, -Force (reinstall a current install), -NoPathUpdate, -ClaudePlugin
# (install Claude Code's maxon-lsp plugin without asking), -NoClaudePlugin (neither offer nor mention it),
# -PrintRoot (print the install directory and exit, before any download).
# Environment: MAXON_INSTALL (default %USERPROFILE%\.maxon), MAXON_DOWNLOAD_BASE (a mirror laid out
# as <base>/v<version>/<asset>, whose <base>/latest redirects to <base>/v<version> for an install with no -Version),
# MAXON_DOWNLOAD_STALL_SECONDS (how long a download may move nothing before it is ended and asked again, default 30).
# Uninstall: delete %USERPROFILE%\.maxon and remove its bin directory from your user PATH.
#
# `maxon upgrade` RUNS THIS SCRIPT, SO ITS INTERFACE IS A CONTRACT WITH EVERY SHIPPED COMPILER: it
# honours MAXON_INSTALL and -NoPathUpdate, and sets $LASTEXITCODE to 0 when the install is current and
# 1 when it is not. Renaming or dropping any of those breaks `maxon upgrade` in every release that
# has it.
#
# The VS Code extension runs it with -PrintRoot and takes its one line of stdout as the directory it
# offers to install into. It relies on [CmdletBinding()] refusing an unknown parameter, so a script
# without -PrintRoot fails the ask instead of installing.
#
# ASCII ONLY: Windows PowerShell 5.1's `irm` decodes a response without a charset as ISO-8859-1.
# NEVER `exit`: under `irm | iex` this runs in whatever session `iex` is in, and `exit` would close it.
# So `powershell -c "irm ... | iex"` exits 0 whatever happened; a caller that needs the status runs
#   & ([scriptblock]::Create((irm https://maxon.dev/install.ps1))); exit $LASTEXITCODE

[CmdletBinding()]
param(
    [string]$Version = '',
    [switch]$Force,
    [switch]$NoPathUpdate,
    [switch]$ClaudePlugin,
    [switch]$NoClaudePlugin,
    [switch]$PrintRoot
)

function Install-Maxon {
    param([string]$RequestedVersion, [bool]$Reinstall, [bool]$UpdatePath, [bool]$InstallClaudePlugin, [bool]$SkipClaudePlugin, [bool]$PrintInstallRoot)

    $ErrorActionPreference = 'Stop'
    if ($InstallClaudePlugin -and $SkipClaudePlugin) {
        throw '-ClaudePlugin and -NoClaudePlugin cannot both be given'
    }
    # A caller's PSModulePath may name another PowerShell edition's modules ahead of this host's:
    # `maxon upgrade` starts Windows PowerShell with the environment of whatever shell started IT, and
    # from pwsh 7 that path names pwsh 7's copies first. This host refuses to load them and then reports
    # Get-FileHash and Expand-Archive as not found, so its own module directory goes first. Nothing here
    # may use a cmdlet: the ones that would be are the ones at risk.
    $hostModules = "$PSHOME\Modules"
    if (-not "$env:PSModulePath;".StartsWith("$hostModules;", [System.StringComparison]::OrdinalIgnoreCase)) {
        $env:PSModulePath = "$hostModules;$env:PSModulePath".TrimEnd(';')
    }

    $repo = 'maxon-lang/maxon'
    $claudePlugin = 'maxon-lsp'
    $installEntries = @('stdlib', 'runtime', 'examples', 'docs')
    $Caller = 'maxon-install'

    # >>> generated from tools/scripts/lib/download.ps1 by tools/sitesync: edit that file, never this block
    $DownloadAttempts = 6
    $DownloadFirstBackoffSeconds = 1
    $DownloadBackoffFactor = 2
    $DownloadDefaultBase = 'https://github.com/maxon-lang/maxon/releases/download'
    $DownloadDefaultLatest = 'https://github.com/maxon-lang/maxon/releases/latest'
    $DownloadRedirectLimit = 10
    # A transfer that moves nothing for this long has stalled, and is asked again, as download.sh has it; MAXON_DOWNLOAD_STALL_SECONDS
    # names another time.
    $DownloadStallSeconds = 30
    if ($env:MAXON_DOWNLOAD_STALL_SECONDS) { $DownloadStallSeconds = [int]$env:MAXON_DOWNLOAD_STALL_SECONDS }
    $DownloadStallMilliseconds = $DownloadStallSeconds * 1000
    $DownloadBufferBytes = 65536
    $DownloadServerErrorFirst = 500
    $DownloadServerErrorLast = 599
    $DownloadTransientStatuses = @(
        [Net.WebExceptionStatus]::Timeout,
        [Net.WebExceptionStatus]::ConnectionClosed,
        [Net.WebExceptionStatus]::ReceiveFailure,
        [Net.WebExceptionStatus]::SendFailure,
        [Net.WebExceptionStatus]::KeepAliveFailure
    )

    function Get-DownloadBase {
        $base = $env:MAXON_DOWNLOAD_BASE
        if (-not $base) { return $DownloadDefaultBase }
        return $base.TrimEnd('/')
    }

    function Get-ReleaseUrl([string]$ForTag, [string]$Asset) {
        return "$(Get-DownloadBase)/$ForTag/$Asset"
    }

    # A mirror names its newest release at <base>/latest, as GitHub does at /releases/latest.
    function Get-LatestReleaseUrl {
        if ($env:MAXON_DOWNLOAD_BASE) { return "$(Get-DownloadBase)/latest" }
        return $DownloadDefaultLatest
    }

    function Test-TransientDownloadFailure([Net.WebException]$Failure) {
        $response = $Failure.Response
        if ($response -is [Net.HttpWebResponse]) {
            $code = [int]$response.StatusCode
            return $code -ge $DownloadServerErrorFirst -and $code -le $DownloadServerErrorLast
        }
        return $DownloadTransientStatuses -contains $Failure.Status
    }

    # What a failed read was answered with, as the line that asks again and the refusal name it.
    function Get-DownloadAnswer([Net.WebException]$Failure) {
        if ($Failure.Response -is [Net.HttpWebResponse]) { return "HTTP $([int]$Failure.Response.StatusCode)" }
        return "$($Failure.Status)"
    }

    # A read is no closure: one is a module of its own, which sees neither this file's variables nor the functions of a script
    # that another script calls.
    # Runs $Read, one attempt at $Url, until it answers: its output is the result, and $false when the host answers 404 (the release
    # holds none such). Any other failure is a refusal naming the URL, a refused connection included: it says nothing about whether the
    # release exists.
    function Invoke-ReleaseRead([string]$Caller, [string]$Url, [scriptblock]$Read) {
        # Windows PowerShell's default protocols include versions GitHub refuses.
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        $delay = $DownloadFirstBackoffSeconds

        for ($attempt = 1; ; $attempt++) {
            try {
                return (& $Read)
            } catch [Net.WebException] {
                $failure = $_.Exception
                while (-not ($failure -is [Net.WebException]) -and $failure.InnerException) { $failure = $failure.InnerException }
                $response = $failure.Response
                if ($response -is [Net.HttpWebResponse] -and $response.StatusCode -eq [Net.HttpStatusCode]::NotFound) { return $false }
                $answer = Get-DownloadAnswer $failure
                if ($attempt -ge $DownloadAttempts -or -not (Test-TransientDownloadFailure $failure)) { throw "${Caller}: cannot read ${Url} (${answer}): $($failure.Message)" }
                [Console]::Error.WriteLine("${Caller}: $Url answered $answer; attempt $attempt of $DownloadAttempts, trying again in $delay s")
            }

            Start-Sleep -Seconds $delay
            $delay = $delay * $DownloadBackoffFactor
        }
    }

    # A response's body into $Destination. A body that stalls or is cut short is the failure of a connection, which is asked
    # again. Each read is waited for here: .NET Core holds no stream of a response to ReadWriteTimeout.
    function Save-ResponseBody($Request, $Response, [string]$Destination) {
        $file = [IO.File]::Create($Destination)
        try {
            $status = [Net.WebExceptionStatus]::ConnectionClosed
            $failed = $null
            try {
                $body = $Response.GetResponseStream()
                $buffer = New-Object byte[] $DownloadBufferBytes
                while ($true) {
                    $read = $body.ReadAsync($buffer, 0, $buffer.Length)
                    if (-not $read.Wait($DownloadStallMilliseconds)) {
                        $status = [Net.WebExceptionStatus]::Timeout
                        $failed = "no byte of the body came for $DownloadStallSeconds s"
                        # Closing a response reads what is left of it, which a stalled one never gives.
                        $Request.Abort()
                        break
                    }
                    if ($read.Result -eq 0) { break }
                    $file.Write($buffer, 0, $read.Result)
                }
            } catch {
                $failed = $_.Exception.Message
            }
            if (-not $failed -and $Response.ContentLength -gt $file.Length) { $failed = "the body ended after $($file.Length) of $($Response.ContentLength) bytes" }
            if ($failed) { throw (New-Object Net.WebException($failed, $status)) }
        } finally {
            $file.Dispose()
        }
    }

    # One read of $Url into $Destination, its redirects followed by hand: with the default base every hop must be https, as
    # the sh scripts hold curl to it.
    function Save-DownloadBody([string]$Caller, [string]$Url, [string]$Destination) {
        $next = [Uri]$Url
        for ($hop = 0; $hop -le $DownloadRedirectLimit; $hop++) {
            if (-not $env:MAXON_DOWNLOAD_BASE -and $next.Scheme -ne 'https') { throw "${Caller}: $Url leads to $next, which is not https" }
            $request = [Net.HttpWebRequest]::Create($next)
            $request.AllowAutoRedirect = $false
            $request.Timeout = $DownloadStallMilliseconds
            $response = $request.GetResponse()
            try {
                $location = $response.Headers['Location']
                if (-not $location) {
                    Save-ResponseBody $request $response $Destination
                    return
                }
                $next = New-Object Uri($next, [string]$location)
            } finally {
                $response.Close()
            }
        }
        throw "${Caller}: $Url redirects more than $DownloadRedirectLimit times"
    }

    # Downloads the asset of the release into $Destination; $false when the release holds none such.
    function Get-ReleaseAsset([string]$Caller, [string]$ForTag, [string]$Asset, [string]$Destination) {
        $url = Get-ReleaseUrl $ForTag $Asset
        $uri = [Uri]$url

        if ($uri.IsFile) {
            if (-not [IO.File]::Exists($uri.LocalPath)) { return $false }
            [IO.File]::Copy($uri.LocalPath, $Destination)
            return $true
        }

        $downloaded = $false
        try {
            $downloaded = Invoke-ReleaseRead $Caller $url { Save-DownloadBody $Caller $url $Destination; $true }
            return $downloaded
        } finally {
            if (-not $downloaded -and [IO.File]::Exists($Destination)) { [IO.File]::Delete($Destination) }
        }
    }

    # The Location the release host answers for the latest release, which names the release it leads to: it is read without following
    # it, so no page is fetched and no API is called.
    function Get-LatestReleaseLocation([string]$Caller) {
        $url = Get-LatestReleaseUrl
        $location = Invoke-ReleaseRead $Caller $url {
            $request = [Net.HttpWebRequest]::Create($url)
            $request.Method = 'HEAD'
            $request.AllowAutoRedirect = $false
            $request.UserAgent = 'maxon-install'
            $request.Timeout = $DownloadStallMilliseconds
            $response = $request.GetResponse()
            try { $response.Headers['Location'] } finally { $response.Close() }
        }

        if ($location -is [bool]) { throw "${Caller}: cannot read ${url}: the host answers 404 (not found)" }
        return $location
    }
    # <<< generated

    function Say([string]$message) { Write-Host "maxon-install: $message" }

    # A version is interpolated into URLs and file names, so anything but a version's own characters is refused.
    function Test-ReleaseVersion([string]$candidate) {
        if ($candidate -notmatch '^[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$') {
            throw "'$candidate' is not a release version (expected X.Y.Z)"
        }
    }

    function Get-InstallRoot {
        $dir = $env:MAXON_INSTALL
        if ([string]::IsNullOrEmpty($dir)) {
            $dir = Join-Path $HOME '.maxon'
        }
        # A relative path would resolve against the process directory, which PowerShell does not keep in step with $PWD.
        if (-not [IO.Path]::IsPathRooted($dir)) {
            throw "MAXON_INSTALL must be an absolute path, not '$dir'"
        }
        $dir = [IO.Path]::GetFullPath($dir).TrimEnd('\')
        if ($dir.Length -le 2) {
            throw "MAXON_INSTALL cannot be the root of a drive"
        }
        return $dir
    }

    function Get-Architecture {
        # The registry answers for the machine; $env:PROCESSOR_ARCHITECTURE answers for this process,
        # which reports AMD64 under emulation on an ARM64 machine.
        $key = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
        $architecture = (Get-ItemProperty -Path $key -Name PROCESSOR_ARCHITECTURE).PROCESSOR_ARCHITECTURE
        switch ($architecture) {
            'AMD64' { return 'x64' }
            'ARM64' { return 'arm64' }
            default { return $architecture.ToLowerInvariant() }
        }
    }

    # The newest release, from where GitHub redirects /releases/latest: no API call, so no rate limit.
    function Get-LatestVersion {
        $location = Get-LatestReleaseLocation $Caller
        if ($location -notmatch '/v([^/]+)$') {
            throw "${Caller}: could not read a version from the latest-release redirect of $(Get-LatestReleaseUrl) ('$location')"
        }
        Test-ReleaseVersion $Matches[1]
        return $Matches[1]
    }

    # Runs a program to completion and returns its exit code and standard output.
    function Invoke-Captured([string]$program, [string]$arguments) {
        $info = New-Object Diagnostics.ProcessStartInfo
        $info.FileName = $program
        $info.Arguments = $arguments
        $info.UseShellExecute = $false
        $info.CreateNoWindow = $true
        $info.RedirectStandardOutput = $true
        $info.RedirectStandardError = $true
        $process = [Diagnostics.Process]::Start($info)
        # Both pipes drain at once, so a child filling one while this waits on the other cannot deadlock.
        $errors = $process.StandardError.ReadToEndAsync()
        $output = $process.StandardOutput.ReadToEnd()
        $process.WaitForExit()
        $errorText = $errors.Result
        return @{ ExitCode = $process.ExitCode; Output = $output; Errors = $errorText }
    }

    # The version an installed compiler reports, or $null when there is none or it answers in a form
    # this script does not know.
    function Get-InstalledVersion([string]$exe) {
        if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) {
            return $null
        }
        try {
            $result = Invoke-Captured $exe 'version'
        } catch {
            return $null
        }
        if ($result.Output -match '^maxon (\S+) ') {
            return $Matches[1]
        }
        return $null
    }

    function Get-Download([string]$tag, [string]$asset, [string]$path) {
        if (-not (Get-ReleaseAsset $Caller $tag $asset $path)) {
            throw "could not download $(Get-ReleaseUrl $tag $asset) (HTTP 404)"
        }
    }

    function Get-ExpectedChecksum([string]$sums, [string]$name) {
        $expected = $null
        foreach ($line in Get-Content -LiteralPath $sums) {
            # `*` before a name is sha256sum's binary-mode marker.
            if ($line -match '^([0-9a-fA-F]{64}) [ *]?(.+)$' -and $Matches[2] -eq $name) {
                $expected = $Matches[1].ToLowerInvariant()
            }
        }
        return $expected
    }

    function Test-Checksum([string]$sums, [string]$file) {
        $name = Split-Path -Leaf $file
        $expected = Get-ExpectedChecksum $sums $name
        if ($null -eq $expected) {
            throw "SHA256SUMS lists no $name"
        }
        $actual = (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash.ToLowerInvariant()
        if ($actual -ne $expected) {
            throw "$name does not match its published checksum; nothing was installed"
        }
    }

    # Antivirus scanners hold a freshly written file open for a moment, so a rename is retried briefly.
    function Move-Entry([string]$from, [string]$to) {
        for ($attempt = 1; ; $attempt++) {
            try {
                if (Test-Path -LiteralPath $from -PathType Container) {
                    [IO.Directory]::Move($from, $to)
                } else {
                    [IO.File]::Move($from, $to)
                }
                return
            } catch {
                if ($attempt -ge 5) {
                    # The .NET exception inside PowerShell's "Exception calling Move" wrapper is the one that names the cause.
                    if ($null -ne $_.Exception.InnerException) {
                        throw $_.Exception.InnerException
                    }
                    throw
                }
                Start-Sleep -Milliseconds 200
            }
        }
    }

    function Clear-Leftover([string]$path) {
        try {
            Remove-Item -LiteralPath $path -Recurse -Force -ErrorAction Stop
        } catch {
            # A leftover still in use (a compiler that is running) is removed by the next run instead.
            Write-Verbose "left $path for the next run to remove"
        }
    }

    # A running maxon.exe cannot be replaced or deleted, but it can be renamed, and bin\ itself cannot
    # be renamed while it runs. So each of $installEntries is swapped whole, the old exe is
    # renamed aside, and the new one moved into its place.
    function Install-Release([string]$root, [string]$unpacked, [string]$id) {
        $bin = Join-Path $root 'bin'
        $exe = Join-Path $bin 'maxon.exe'
        $retired = Join-Path $root ".retired-$id"
        $null = New-Item -ItemType Directory -Path $retired
        $placed = New-Object Collections.Generic.List[string]
        $aside = $null

        try {
            # THE ARCHIVE DECIDES WHICH TIERS EXIST. `runtime\` is absent from releases that predate it,
            # and this script installs any version, so an entry the archive does not carry is only retired.
            foreach ($entry in $installEntries) {
                $current = Join-Path $root $entry
                if (Test-Path -LiteralPath $current) {
                    Move-Entry $current (Join-Path $retired $entry)
                }
                $incoming = Join-Path $unpacked $entry
                if (-not (Test-Path -LiteralPath $incoming)) { continue }
                Move-Entry $incoming $current
                $placed.Add($entry)
            }

            if (Test-Path -LiteralPath $exe) {
                # Not maxon.old.exe: bin\ is on PATH, and PATHEXT would make that a runnable `maxon.old`.
                $aside = "$exe.old"
                for ($n = 1; Test-Path -LiteralPath $aside; $n++) {
                    $aside = "$exe.old$n"
                }
                Move-Entry $exe $aside
            }
            Move-Entry (Join-Path $unpacked 'maxon.exe') $exe
        } catch {
            $reason = $_.Exception.Message
            if ($null -ne $aside -and -not (Test-Path -LiteralPath $exe)) {
                Move-Entry $aside $exe
            }
            for ($i = $placed.Count - 1; $i -ge 0; $i--) {
                Remove-Item -LiteralPath (Join-Path $root $placed[$i]) -Recurse -Force
            }
            foreach ($entry in $installEntries) {
                $saved = Join-Path $retired $entry
                if (Test-Path -LiteralPath $saved) {
                    Move-Entry $saved (Join-Path $root $entry)
                }
            }
            Clear-Leftover $retired
            throw "could not move the new release into $root, so the previous install is unchanged. Close running Maxon processes, the VS Code language server included, and run this again. ($reason)"
        }

        Clear-Leftover $retired
        if ($null -ne $aside) {
            Clear-Leftover $aside
        }
    }

    function Add-ToUserPath([string]$dir) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
        try {
            $names = $key.GetValueNames()
            $kind = [Microsoft.Win32.RegistryValueKind]::ExpandString
            $current = ''
            if ($names -contains 'Path') {
                $kind = $key.GetValueKind('Path')
                # Read unexpanded, so %VARIABLE% entries survive the rewrite.
                $current = $key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
            }

            $wanted = $dir.TrimEnd('\')
            foreach ($entry in ($current -split ';')) {
                $expanded = [Environment]::ExpandEnvironmentVariables($entry.Trim()).TrimEnd('\')
                if ($expanded -ieq $wanted) {
                    return $false
                }
            }

            $updated = if ($current.Trim(';').Length -eq 0) { $dir } else { $current.TrimEnd(';') + ';' + $dir }
            $key.SetValue('Path', $updated, $kind)
        } finally {
            $key.Close()
        }

        # Setting any user variable through .NET broadcasts WM_SETTINGCHANGE, which is what makes new
        # terminals started from Explorer read the new PATH. The registry write above does not, and
        # writing Path itself through .NET would flatten a REG_EXPAND_SZ value to REG_SZ.
        [Environment]::SetEnvironmentVariable('MAXON_INSTALL_REFRESH', '1', 'User')
        [Environment]::SetEnvironmentVariable('MAXON_INSTALL_REFRESH', $null, 'User')
        return $true
    }

    # The program that started this PowerShell, or $null when that cannot be told. A process ID is reused
    # once its process exits, so a "parent" created after this process is an unrelated one.
    function Get-ParentProcessName {
        try {
            $self = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $PID"
            $parent = Get-CimInstance -ClassName Win32_Process -Filter "ProcessId = $($self.ParentProcessId)"
        } catch {
            Write-Verbose "could not look up the process that started this one ($($_.Exception.Message))"
            return $null
        }
        if ($null -eq $parent -or $parent.CreationDate -gt $self.CreationDate) {
            return $null
        }
        return $parent.Name
    }

    # The line that appends $dir to PATH in the shell named, or $null for a program that is not a shell
    # this script can spell one for, such as the terminal an `irm | iex` session runs in.
    function Get-PathLine([string]$shell, [string]$dir) {
        switch ($shell) {
            'cmd.exe' { return "set ""PATH=%PATH%;$dir""" }
            { $_ -in 'powershell.exe', 'pwsh.exe' } { return "`$env:Path += ';$($dir.Replace("'", "''"))'" }
            # Git Bash, MSYS2 and Cygwin, whose PATH holds POSIX spellings of Windows directories.
            { $_ -in 'bash.exe', 'sh.exe', 'zsh.exe' } { return "export PATH=""`$PATH:`$(cygpath -u '$($dir.Replace("'", "'\''"))')""" }
        }
        return $null
    }

    function Test-CanAsk {
        if (-not [Environment]::UserInteractive -or [Console]::IsInputRedirected -or [Console]::IsOutputRedirected) {
            return $false
        }
        # `maxon upgrade` starts this PowerShell with -NonInteractive, and its console is still a terminal.
        foreach ($argument in [Environment]::GetCommandLineArgs()) {
            if ($argument -like '-noni*') {
                return $false
            }
        }
        return $true
    }

    function Install-ClaudePlugin([string]$claude, [string]$installLine) {
        & $claude plugin install $claudePlugin --marketplace $repo
        if ($LASTEXITCODE -ne 0) {
            Say "could not install the Claude Code plugin; the Maxon install itself is complete. To try again: $installLine"
        }
    }

    # The plugin starts `maxon lsp`, which a release older than the language server lacks, so a pinned
    # older install gets a plugin whose server does not start. Nothing here asks the installed compiler.
    function Request-ClaudePlugin {
        if ($SkipClaudePlugin) {
            return
        }
        $claude = Get-Command claude -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($null -eq $claude) {
            if ($InstallClaudePlugin) {
                Say "-ClaudePlugin: claude is not on PATH, so Claude Code's $claudePlugin plugin was not installed"
            }
            return
        }
        try {
            $listed = Invoke-Captured $claude.Source 'plugin list --json'
        } catch {
            return
        }
        if ($listed.Output -match ('"' + [regex]::Escape($claudePlugin) + '@')) {
            return
        }

        $installLine = "claude plugin install $claudePlugin --marketplace $repo"
        if ($InstallClaudePlugin) {
            Install-ClaudePlugin $claude.Source $installLine
            return
        }

        if (Test-CanAsk) {
            Write-Host -NoNewline "maxon-install: Claude Code is installed. Install its $claudePlugin plugin, which gives it the Maxon language server? [Y/n] "
            $answer = [Console]::ReadLine()
            if ($null -ne $answer -and $answer.Trim() -match '^(y|yes)?$') {
                Install-ClaudePlugin $claude.Source $installLine
                return
            }
        }

        Say "to give Claude Code the Maxon language server, run: $installLine"
    }

    if ([Environment]::OSVersion.Platform -ne [PlatformID]::Win32NT) {
        throw 'this installer is for Windows; on macOS or Linux run: curl -fsSL https://maxon.dev/install.sh | sh'
    }

    if ($PrintInstallRoot) {
        # `$dir = & $install -PrintRoot` captures the pipeline, which Write-Host bypasses.
        Write-Output (Get-InstallRoot)
        return
    }

    $target = "$(Get-Architecture)-windows"

    $root = Get-InstallRoot
    $bin = Join-Path $root 'bin'
    $exe = Join-Path $bin 'maxon.exe'

    $pinned = -not [string]::IsNullOrEmpty($RequestedVersion)
    if ($pinned) {
        $RequestedVersion = $RequestedVersion -replace '^v', ''
        Test-ReleaseVersion $RequestedVersion
    }

    $release = if ($pinned) { $RequestedVersion } else { Get-LatestVersion }

    if (-not $Reinstall -and (Test-Path -LiteralPath (Join-Path $root 'stdlib') -PathType Container) -and (Get-InstalledVersion $exe) -eq $release) {
        if ($pinned) {
            Say "Maxon $release is already installed in $root (-Force reinstalls it)"
        } else {
            Say "Maxon $release, the latest release, is already installed in $root (-Force reinstalls it)"
        }
    } else {
        # A directory that already holds any of $installEntries of its own is not ours to replace.
        if (-not (Test-Path -LiteralPath $exe)) {
            foreach ($entry in $installEntries) {
                if (Test-Path -LiteralPath (Join-Path $root $entry)) {
                    throw "$root\$entry exists and $root holds no bin\maxon.exe, so it is not a Maxon install; set MAXON_INSTALL to a new directory"
                }
            }
        }

        Say "installing Maxon $release for $target into $root"
        $null = New-Item -ItemType Directory -Path $bin -Force

        # Leftovers from an earlier run, including an old maxon.exe that was still running then.
        Get-ChildItem -LiteralPath $bin -Filter 'maxon.exe.old*' -Force | ForEach-Object { Clear-Leftover $_.FullName }
        Get-ChildItem -LiteralPath $root -Force | Where-Object { $_.Name -like '.staging-*' -or $_.Name -like '.retired-*' } |
            ForEach-Object { Clear-Leftover $_.FullName }

        # Staged beside the install so every move below stays on one volume, where it is a rename.
        $id = [Guid]::NewGuid().ToString('N').Substring(0, 8)
        $staging = Join-Path $root ".staging-$id"
        $null = New-Item -ItemType Directory -Path $staging
        try {
            $asset = "maxon-$release-$target.zip"
            $zip = Join-Path $staging $asset
            $sums = Join-Path $staging 'SHA256SUMS'
            # SHA256SUMS before the archive: it lists exactly the builds this release has, so a machine it
            # does not list is refused by name before its archive is requested. install-script.yml's mirror
            # tests pin that order.
            Get-Download "v$release" 'SHA256SUMS' $sums
            if ($null -eq (Get-ExpectedChecksum $sums $asset)) {
                throw "Maxon v$release has no build for $target"
            }
            Get-Download "v$release" $asset $zip
            Test-Checksum $sums $zip

            $expanded = Join-Path $staging 'expanded'
            # ZipFile rather than Expand-Archive, which takes minutes over the stdlib on Windows PowerShell 5.1.
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory($zip, $expanded)
            $unpacked = Join-Path $expanded "maxon-$release-$target"
            foreach ($required in @('maxon.exe', 'stdlib', 'examples')) {
                if (-not (Test-Path -LiteralPath (Join-Path $unpacked $required))) {
                    throw "$asset does not hold maxon.exe, stdlib\ and examples\ in maxon-$release-$target\"
                }
            }

            # A negative exit code is an NTSTATUS from the loader: the image did not start at all. Any
            # other status is the compiler running and answering, and older releases answer `version` differently.
            try {
                $smoke = Invoke-Captured (Join-Path $unpacked 'maxon.exe') 'version'
            } catch {
                throw "the downloaded compiler does not run on this machine ($($_.Exception.Message))"
            }
            if ($smoke.ExitCode -lt 0) {
                throw ('the downloaded compiler does not run on this machine (exit 0x{0:X8})' -f $smoke.ExitCode)
            }

            Install-Release $root $unpacked $id
        } finally {
            Clear-Leftover $staging
        }

        # $null is a release that answers `version` in a form this script does not read.
        $reported = Get-InstalledVersion $exe
        if ($null -ne $reported -and $reported -ne $release) {
            throw "the installed compiler reports $reported, not $release"
        }
        Say "installed Maxon $release in $root"
    }

    $onSessionPath = $false
    foreach ($entry in ($env:Path -split ';')) {
        if ($entry.Trim().TrimEnd('\') -ieq $bin) {
            $onSessionPath = $true
        }
    }

    if ($UpdatePath) {
        if (Add-ToUserPath $bin) {
            Say "added $bin to your user PATH; terminals opened from now on find ``maxon``"
        }
        if (-not $onSessionPath) {
            # Appended, not prepended: the same precedence a new terminal will give it.
            $env:Path = $env:Path.TrimEnd(';') + ';' + $bin

            # This session inherited its PATH, so a shell that started it lacks the directory too, and
            # outlives it: `powershell -c` from cmd.exe ends with this script.
            $caller = Get-ParentProcessName
            $line = if ($null -eq $caller) { $null } else { Get-PathLine $caller $bin }
            if ($null -ne $line) {
                Say "the $caller that started this PowerShell keeps its own PATH; to run ``maxon`` in it now:  $line"
            }
        }
    } elseif (-not $onSessionPath) {
        Say "$bin is not on your PATH; add it to run ``maxon`` by name"
    }

    $found = Get-Command maxon -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($null -ne $found -and $found.Source -ine $exe) {
        Say "warning: $($found.Source) comes first on your PATH, so ``maxon`` runs that one"
    }

    Request-ClaudePlugin
}

# A script block of its own, so nothing it assigns lands in the session `irm | iex` runs in.
& {
    param([string]$RequestedVersion, [bool]$Reinstall, [bool]$UpdatePath, [bool]$InstallClaudePlugin, [bool]$SkipClaudePlugin, [bool]$PrintInstallRoot)
    try {
        Install-Maxon -RequestedVersion $RequestedVersion -Reinstall $Reinstall -UpdatePath $UpdatePath -InstallClaudePlugin $InstallClaudePlugin -SkipClaudePlugin $SkipClaudePlugin -PrintInstallRoot $PrintInstallRoot
        $global:LASTEXITCODE = 0
    } catch {
        $global:LASTEXITCODE = 1
        # A refusal of the download (Get-ReleaseAsset) names its caller itself.
        $message = $_.Exception.Message
        if (-not $message.StartsWith('maxon-install: ')) { $message = "maxon-install: $message" }
        [Console]::Error.WriteLine($message)
    }
} $Version $Force.IsPresent (-not $NoPathUpdate.IsPresent) $ClaudePlugin.IsPresent $NoClaudePlugin.IsPresent $PrintRoot.IsPresent
Remove-Item -Path Function:\Install-Maxon
