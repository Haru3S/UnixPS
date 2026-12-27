# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Tag, [string]$OutputDirectory = (Join-Path (Split-Path $PSScriptRoot -Parent) 'dist/release'))
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$version = (Import-PowerShellDataFile (Join-Path $root 'UnixPS.psd1')).ModuleVersion
if ($version -cnotmatch '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$' -or $Tag -cne "v$version" -or
    [IO.File]::ReadAllText((Join-Path $root 'version.txt')).Trim() -cne $version) {
    throw 'Release tag, manifest and version.txt must identify the same stable version.'
}
$checksumPath = Join-Path $OutputDirectory 'SHA256SUMS.txt'
if (Test-Path -LiteralPath $checksumPath) { throw 'Release output exists; use a fresh directory.' }
$files = @(foreach ($kind in @('Source', 'Runtime')) {
    & (Join-Path $PSScriptRoot 'package.ps1') -Kind $kind -OutputDirectory $OutputDirectory
})
Add-Type -AssemblyName System.IO.Compression.FileSystem
$runtime = $files | Where-Object Name -eq "UnixPS-$version-runtime.zip"
$archive = [IO.Compression.ZipFile]::OpenRead($runtime.FullName)
try {
    $reader = [IO.StreamReader]::new($archive.GetEntry('UnixPS/package.json').Open())
    try { $inventory = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
    if ($inventory.PackageId -cne 'UnixPS' -or $inventory.Version -cne $version -or $archive.Entries.Count -ne $inventory.Files.Count + 1) {
        throw 'Release runtime inventory/version mismatch.'
    }
    foreach ($file in $inventory.Files) {
        $stream = $archive.GetEntry('UnixPS/' + $file.Path).Open()
        $hash = [Security.Cryptography.SHA256]::Create()
        try { $actual = ([BitConverter]::ToString($hash.ComputeHash($stream))).Replace('-', '').ToLowerInvariant() }
        finally { $stream.Dispose(); $hash.Dispose() }
        if ($actual -cne $file.SHA256) { throw 'Release runtime inventory hash mismatch.' }
    }
} finally { $archive.Dispose() }
$lines = @($files | Sort-Object Name | ForEach-Object {
    (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash.ToLowerInvariant() + '  ' + $_.Name
})
# One format is consumed by bootstrap, standard checksum tools and release users.
[IO.File]::WriteAllText($checksumPath, ($lines -join "`n") + "`n", [Text.UTF8Encoding]::new($false))
$files
Get-Item -LiteralPath $checksumPath
