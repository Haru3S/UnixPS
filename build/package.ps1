# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding(SupportsShouldProcess)]
param([string]$OutputDirectory)
$ErrorActionPreference='Stop'
$root=[IO.Path]::GetFullPath((Split-Path $PSScriptRoot -Parent))
if (-not $OutputDirectory) { $OutputDirectory=Join-Path $root 'dist' }
$manifest=Import-PowerShellDataFile (Join-Path $root 'UnixPS.psd1')
$version=[IO.File]::ReadAllText((Join-Path $root 'version.txt')).Trim()
if ($version -ne $manifest.ModuleVersion -or $version -notmatch '^\d+\.\d+\.\d+$') { throw 'Package version metadata is not synchronized.' }
$required=@('LICENSE.md','licenses/CC-BY-4.0.md','licenses/README.md','licenses/THIRD-PARTY-NOTICES.md',
    'themes/licenses/catppuccin-mocha.txt','themes/licenses/dracula.txt','themes/licenses/nord.txt',
    '.github/assets/LICENSE-tabler-icons.txt','native/coreutils-color.cs','build/package.ps1')
foreach($relative in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $relative) -PathType Leaf)) { throw "Required package license/source file missing: $relative" }
}
$paths=[Collections.Generic.SortedSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach($relative in @('.editorconfig','.gitattributes','.gitignore','AGENTS.md','README.md','LICENSE.md','version.txt',
    'UnixPS.psd1','UnixPS.psm1','config.psd1','install.ps1','uninstall.ps1')) {
    $null=$paths.Add((Join-Path $root $relative))
}
foreach($relative in @('commands','private','native','themes','licenses','build','docs/dev','docs/agents','.github/assets','.github/wiki','tests')) {
    $directory=Join-Path $root $relative
    # Select source/document extensions only; tests are flat so fixtures never enter packages.
    $items=if ($relative -eq 'tests') { Get-ChildItem -LiteralPath $directory -File -Force } else { Get-ChildItem -LiteralPath $directory -File -Force -Recurse }
    foreach($file in $items) {
        if ($file.Extension -in @('.ps1','.psm1','.psd1','.cs','.md','.txt','.svg')) { $null=$paths.Add($file.FullName) }
    }
}
foreach($path in $paths) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Package input missing: $path" }
    # Reject linked files or parents so a source archive cannot follow external assets.
    $item=Get-Item -LiteralPath $path -Force
    while($item -and $item.FullName -ne $root) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "Linked package input is unsupported: $path" }
        $item=Get-Item -LiteralPath (Split-Path $item.FullName -Parent) -Force
    }
}
$destination=Join-Path ([IO.Path]::GetFullPath($OutputDirectory)) "UnixPS-$version-source.zip"
if (-not $PSCmdlet.ShouldProcess($destination,'Create local UnixPS source archive with license notices')) { return }
$null=[IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$stream=$null; $archive=$null; $created=$false
try {
    $stream=[IO.File]::Open($destination,[IO.FileMode]::CreateNew,[IO.FileAccess]::ReadWrite,[IO.FileShare]::None)
    $created=$true
    $archive=[IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create,$true)
    foreach($path in $paths) {
        $relative=$path.Substring($root.Length+1).Replace('\','/')
        $null=[IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive,$path,"UnixPS/$relative",[IO.Compression.CompressionLevel]::Optimal)
    }
} catch {
    if ($archive) { $archive.Dispose(); $archive=$null }
    if ($stream) { $stream.Dispose(); $stream=$null }
    if ($created) { Remove-Item -LiteralPath $destination -Force }
    throw
} finally {
    if ($archive) { $archive.Dispose() }
    if ($stream) { $stream.Dispose() }
}
Get-Item -LiteralPath $destination
