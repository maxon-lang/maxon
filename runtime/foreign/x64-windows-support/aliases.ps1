# Each line of oldnames.txt is a name that Microsoft's oldnames.lib stands for and the function of ucrtbase that it is
# another name of. It becomes two objects, the name and its import form, each a weak external of the ALIAS kind, so that
# a library's own definition of the name comes before it. The objects are written into the current folder, and their
# names, in the list's order, into oldnames.rsp for lib.

$ErrorActionPreference = 'Stop'

$objects = foreach ($line in [System.IO.File]::ReadAllLines("$PSScriptRoot\oldnames.txt")) {
    $name, $target = $line -split ' '
    foreach ($form in '', '__imp_') {
        $alias = "$form$name"
        $kind = if ($form) { 'QWORD' } else { 'PROC' }
        $source = Join-Path $PWD "$alias.asm"
        [System.IO.File]::WriteAllText($source, "EXTERN $form$($target):$kind`nALIAS <$alias> = <$form$target>`nEND`n")
        $said = ml64 /nologo /c /Brepro "$alias.asm"
        if ($LASTEXITCODE -ne 0) { throw "ml64 failed on $alias.asm: $said" }
        Remove-Item $source
        "$alias.obj"
    }
}

& "$PSScriptRoot\nameless.ps1" $objects
[System.IO.File]::WriteAllLines((Join-Path $PWD 'oldnames.rsp'), [string[]]$objects)
