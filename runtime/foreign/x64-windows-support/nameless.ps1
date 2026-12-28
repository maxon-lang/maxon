# ml64 writes the full path of its object into the object's symbols for a debugger, and a stamp that depends on it,
# and has no switch against either. This cuts the symbols down to their signature and clears the stamp, so that an
# object holds no path and is the same wherever it is assembled.
param([Parameter(Mandatory, ValueFromRemainingArguments)][string[]]$Objects)

$ErrorActionPreference = 'Stop'

$fileHeaderBytes = 20
$sectionHeaderBytes = 40
$symbolBytes = 18
$stampAt = 4
$signatureBytes = 4

foreach ($object in $Objects) {
    $path = (Resolve-Path $object).Path
    $bytes = [System.IO.File]::ReadAllBytes($path)

    $header = -1
    for ($i = 0; $i -lt [System.BitConverter]::ToUInt16($bytes, 2); $i++) {
        $at = $fileHeaderBytes + $i * $sectionHeaderBytes
        if ([System.Text.Encoding]::ASCII.GetString($bytes, $at, 8) -ceq '.debug$S') { $header = $at; $number = $i + 1 }
    }
    if ($header -lt 0) { throw "$object has no .debug`$S section" }

    $size = [System.BitConverter]::ToUInt32($bytes, $header + 16)
    $start = [System.BitConverter]::ToUInt32($bytes, $header + 20)
    $symbols = [System.BitConverter]::ToUInt32($bytes, 8)
    if ($start + $size -ne $symbols) { throw "$object keeps something between .debug`$S and its symbols" }
    $cut = $size - $signatureBytes

    [System.BitConverter]::GetBytes([uint32]0).CopyTo($bytes, $stampAt)
    [System.BitConverter]::GetBytes([uint32]$signatureBytes).CopyTo($bytes, $header + 16)
    [System.BitConverter]::GetBytes([uint32]($symbols - $cut)).CopyTo($bytes, 8)

    # The section's own symbol repeats its length and a checksum of it.
    for ($i = 0; $i -lt [System.BitConverter]::ToUInt32($bytes, 12); $i++) {
        $at = $symbols + $i * $symbolBytes
        $aux = $bytes[$at + 17]
        if ($aux -gt 0 -and [System.BitConverter]::ToInt16($bytes, $at + 12) -eq $number -and $bytes[$at + 16] -eq 3) {
            [System.BitConverter]::GetBytes([uint32]$signatureBytes).CopyTo($bytes, $at + $symbolBytes)
            [System.BitConverter]::GetBytes([uint32]0).CopyTo($bytes, $at + $symbolBytes + 8)
        }
        $i += $aux
    }

    $kept = [byte[]]::new($bytes.Length - $cut)
    [System.Array]::Copy($bytes, 0, $kept, 0, $start + $signatureBytes)
    [System.Array]::Copy($bytes, $symbols, $kept, $start + $signatureBytes, $bytes.Length - $symbols)
    [System.IO.File]::WriteAllBytes($path, $kept)
}
