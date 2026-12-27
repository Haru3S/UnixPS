# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding(SupportsShouldProcess)]
param([string]$OutputDirectory, [ValidateSet('Source', 'Runtime')][string]$Kind = 'Source')
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Split-Path $PSScriptRoot -Parent))
if (-not $OutputDirectory) {
    $OutputDirectory = Join-Path $root 'dist'
}
$manifest = Import-PowerShellDataFile (Join-Path $root 'UnixPS.psd1')
$version = [IO.File]::ReadAllText((Join-Path $root 'version.txt')).Trim()
if ($version -ne $manifest.ModuleVersion -or $version -notmatch '^\d+\.\d+\.\d+$') {
    throw 'Package version metadata is not synchronized.'
}
$required = @('LICENSE.md', 'licenses/CC-BY-4.0.md', 'licenses/README.md', 'licenses/THIRD-PARTY-NOTICES.md',
'themes/licenses/catppuccin-mocha.txt', 'themes/licenses/dracula.txt', 'themes/licenses/nord.txt',
'.github/assets/LICENSE-tabler-icons.txt', 'native/coreutils-color.cs', 'native/watch-process.cs', 'native/graphics.cs', 'commands/system/sysinfo.ps1', 'private/sysinfo.ps1', 'private/watch.ps1', 'build/package.ps1')
foreach ($relative in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $root $relative) -PathType Leaf)) {
        throw "Required package license/source file missing: $relative"
    }
}
$paths = [Collections.Generic.SortedSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$rootFiles = @('LICENSE.md', 'version.txt', 'UnixPS.psd1', 'UnixPS.psm1', 'config.psd1', 'install.ps1', 'uninstall.ps1')
if ($Kind -eq 'Source') {
    $rootFiles += @('.editorconfig', '.gitattributes', '.gitignore', 'AGENTS.md', 'README.md', 'bootstrap.ps1')
}
foreach ($relative in $rootFiles) {
    $null = $paths.Add((Join-Path $root $relative))
}
$directories = @('commands', 'private', 'native', 'themes', 'licenses', 'packaging', 'docs/dev', '.github/assets', '.github/wiki')
if ($Kind -eq 'Source') {
    $directories += @('build', 'docs/agents', 'tests', '.github/workflows')
}
foreach ($relative in $directories) {
    $directory = Join-Path $root $relative
    # Select source/document extensions only; tests are flat so fixtures never enter packages.
    $items = if ($relative -eq 'tests') {
        Get-ChildItem -LiteralPath $directory -File -Force
    } else {
        Get-ChildItem -LiteralPath $directory -File -Force -Recurse
    }
    foreach ($file in $items) {
        $relativeFile = $file.FullName.Substring($root.Length+1).Replace('\', '/')
        $isScreenshotAsset = $relativeFile.StartsWith('.github/assets/screenshots/', [StringComparison]::OrdinalIgnoreCase)
        # Only the curated screenshot directory admits raster images. Its raw
        # capture logs/transcripts stay out of both distributable payloads.
        $extensions = if ($relative -eq '.github/workflows') { @('.yml', '.yaml') }
        elseif ($isScreenshotAsset) { @('.md', '.png', '.jpg', '.jpeg', '.webp') }
        else { @('.ps1', '.psm1', '.psd1', '.cs', '.md', '.txt', '.svg') }
        if ($file.Extension -in $extensions) {
            $null = $paths.Add($file.FullName)
        }
    }
}
foreach ($path in $paths) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
        throw "Package input missing: $path"
    }
    # Reject linked files or parents so a source archive cannot follow external assets.
    $item = Get-Item -LiteralPath $path -Force
    while ($item -and $item.FullName -ne $root) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Linked package input is unsupported: $path"
        }
        $item = Get-Item -LiteralPath (Split-Path $item.FullName -Parent) -Force
    }
}
$destination = Join-Path ([IO.Path]::GetFullPath($OutputDirectory)) "UnixPS-$version-$($Kind.ToLowerInvariant()).zip"
if (-not $PSCmdlet.ShouldProcess($destination, 'Create local UnixPS source archive with license notices')) {
    return
}
$null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$stream = $null
$archive = $null
$created = $false
try {
    $stream = [IO.File]::Open($destination, [IO.FileMode]::CreateNew, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    $created = $true
    $archive = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create, $true)
    $inventory = @()
    $timestamp = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
    foreach ($path in $paths) {
        $relative = $path.Substring($root.Length+1).Replace('\', '/')
        if ($Kind -eq 'Runtime' -and $relative -eq 'packaging/README.md') {
            $relative = 'README.md'
        }
        $entry = $archive.CreateEntry("UnixPS/$relative", [IO.Compression.CompressionLevel]::Optimal)
        $entry.LastWriteTime = $timestamp
        $inputStream = $null
        $outputStream = $null
        try {
            # Acquire both inside the protected scope: entry.Open can fail after
            # the source stream has already been acquired.
            $inputStream = [IO.File]::OpenRead($path)
            $outputStream = $entry.Open()
            $inputStream.CopyTo($outputStream)
        } finally {
            if ($outputStream) { $outputStream.Dispose() }
            if ($inputStream) { $inputStream.Dispose() }
        }
        $inventory += ([ordered]@{
            Path = $relative
            SHA256 = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant()
        })
    }
    if ($Kind -eq 'Runtime') {
        $entry = $archive.CreateEntry('UnixPS/package.json')
        $entry.LastWriteTime = $timestamp
        $writer = [IO.StreamWriter]::new($entry.Open(), [Text.UTF8Encoding]::new($false))
        try {
            $writer.Write((([ordered]@{
                PackageId = 'UnixPS'
                Version = $version
                Files = $inventory
            }) | ConvertTo-Json -Depth 6))
        }
        finally {
            $writer.Dispose()
        }
    }
} catch {
    if ($archive) {
        $archive.Dispose()
        $archive = $null
    }
    if ($stream) {
        $stream.Dispose()
        $stream = $null
    }
    if ($created) {
        Remove-Item -LiteralPath $destination -Force
    }
    throw
} finally {
    if ($archive) {
        $archive.Dispose()
    }
    if ($stream) {
        $stream.Dispose()
    }
}
Get-Item -LiteralPath $destination
