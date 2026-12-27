# SPDX-License-Identifier: GPL-3.0-or-later
# Offline legal-content and real source-package validation. No publication/installation.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
function Assert-License($Condition, $Message) {
    if (-not $Condition) {
        throw $Message
    }
    "PASS: $Message"
}
function Get-LegalFingerprint([string]$Text) {
    $text = [regex]::Replace($Text, '(?m)^#{1,3} ', '')
    $text = [regex]::Replace($text, '\*\*(\d+\.)\*\*', '$1')
    $text = $text.Replace('\<', '<').Replace('\>', '>')
    $text = [regex]::Replace($text, '(?m)^(?:=+|---)\s*$', '')
    $text = [regex]::Replace($text, '\s+', ' ').Trim()
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        ([BitConverter]::ToString($hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($text)))).Replace('-', '').ToLowerInvariant()
    }
    finally {
        $hash.Dispose()
    }
}
$expected = @{
    'LICENSE.md' = '972a178adadacfbdddec346b16d45fd4ed9937ec5e4a5bb46d8685ba4e73a0b1'
    'licenses/CC-BY-4.0.md' = '2f6dfc481cb4bbe299bc1e74168d2543f6289072b16764a1989025fd43a59dc2'
}
foreach ($relative in $expected.Keys) {
    $text = [IO.File]::ReadAllText((Join-Path $root $relative))
    Assert-License (-not $text.Contains('```') -and -not $text.Contains('~~~')) "$relative uses Markdown without code fences"
    Assert-License ((Get-LegalFingerprint $text) -eq $expected[$relative]) "$relative retains complete official legal wording"
}
$data = Test-ModuleManifest (Join-Path $root 'UnixPS.psd1')
Assert-License ($data.PrivateData.Licensing.Software -eq 'GPL-3.0-or-later' -and $data.PrivateData.Licensing.Documentation -eq 'CC-BY-4.0') 'manifest declares both scoped SPDX identifiers'
Assert-License ($data.PrivateData.PSData.LicenseUri -eq 'https://www.gnu.org/licenses/gpl-3.0.html') 'standard module LicenseUri uses the official legal text'
Assert-License ($data.PrivateData.Licensing.DocumentationCode -eq 'GPL-3.0-or-later' -and $data.PrivateData.Licensing.AgentInstructions -eq 'GPL-3.0-or-later') 'manifest keeps code examples and agent instructions under GPL'
Assert-License ([IO.File]::ReadAllText((Join-Path $root 'AGENTS.md')).StartsWith('<!-- SPDX-License-Identifier: GPL-3.0-or-later -->')) 'AGENTS.md is explicitly GPL in its entirety'
Assert-License ([IO.File]::ReadAllText((Join-Path $root 'README.md')).StartsWith('<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->')) 'README identifies separate prose and code-example grants'
Assert-License ([IO.File]::ReadAllText((Join-Path $root 'licenses/README.md')).Contains('at your option, any later version')) 'project grant explicitly establishes the GPL or-later option'
& "$root/build/package.ps1" -WhatIf
'PASS: default package output path resolves without an explicit parameter'
$fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
try {
    $null = New-Item -ItemType Directory -Path $fixture
    $preview = Join-Path $fixture 'preview'
    & "$root/build/package.ps1" -OutputDirectory $preview -WhatIf
    Assert-License (-not (Test-Path -LiteralPath $preview)) 'package preview writes no files'
    $package = & "$root/build/package.ps1" -OutputDirectory (Join-Path $fixture 'output')
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($package.FullName)
    try {
        $names = @($zip.Entries | ForEach-Object FullName)
        foreach ($relative in @('LICENSE.md', 'licenses/CC-BY-4.0.md', 'licenses/README.md', 'licenses/THIRD-PARTY-NOTICES.md',
        'themes/licenses/catppuccin-mocha.txt', 'themes/licenses/dracula.txt', 'themes/licenses/nord.txt',
        '.github/assets/LICENSE-tabler-icons.txt', '.github/assets/terminal-2.svg', '.github/assets/terminal-2-dark.svg',
        'native/coreutils-color.cs', 'build/package.ps1', 'build/sync-wiki.ps1', '.github/workflows/wiki.yml', 'bootstrap.ps1', 'build/release.ps1', '.github/workflows/release.yml', 'install.ps1', 'uninstall.ps1', 'tests/licensing.ps1')) {
            Assert-License ($names -contains "UnixPS/$relative") "source archive includes $relative"
        }
        Assert-License (@($names | Where-Object {
            $_ -match '/(bin|dist|\.git|docs/reports)/|/tests/\.tmp-|/CHANGELOG\.md$|\.exe$|\.unixps\.json$'
        }).Count -eq 0) 'source archive excludes generated binaries, dependencies and local state'
        foreach ($entry in $zip.Entries) {
            $stream = $entry.Open()
            $memory = [IO.MemoryStream]::new()
            try {
                $stream.CopyTo($memory)
                $original = [IO.File]::ReadAllBytes((Join-Path $root $entry.FullName.Substring(7)))
                if ([Convert]::ToBase64String($original) -cne [Convert]::ToBase64String($memory.ToArray())) {
                    throw "Archive changed source/notice bytes: $($entry.FullName)"
                }
            } finally {
                $memory.Dispose()
                $stream.Dispose()
            }
        }
        'PASS: every source/notice archive entry preserves its original bytes'
    } finally {
        $zip.Dispose()
    }
    $caught = $false
    try {
        & "$root/build/package.ps1" -OutputDirectory $package.DirectoryName | Out-Null
    } catch {
        $caught = $true
    }
    Assert-License $caught 'package builder refuses to overwrite an existing archive'
    $extracted = Join-Path $fixture 'extracted'
    [IO.Compression.ZipFile]::ExtractToDirectory($package.FullName, $extracted)
    $packagedRoot = Join-Path $extracted 'UnixPS'
    Import-Module "$packagedRoot/UnixPS.psd1" -Force -NoClobber -DisableNameChecking -ArgumentList Native
    try {
        Assert-License ((Get-Module UnixPS).ExportedFunctions.Count -eq 12 -and (Get-Module UnixPS).ModuleBase -eq $packagedRoot) 'packaged module imports with its source and notices present'
    }
    finally {
        Remove-Module UnixPS
    }
    # A tiny image is a disposable packaging fixture, never a terminal capture.
    $screenshots = Join-Path $packagedRoot '.github/assets/screenshots'
    $null = [IO.Directory]::CreateDirectory($screenshots)
    $image = [Convert]::FromBase64String('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+j6GQAAAAASUVORK5CYII=')
    [IO.File]::WriteAllBytes((Join-Path $screenshots 'packaging-fixture.png'), $image)
    [IO.File]::WriteAllBytes((Join-Path $packagedRoot '.github/assets/unselected.png'), $image)
    [IO.File]::WriteAllText((Join-Path $screenshots 'capture.txt'), 'PRIVATE fixture transcript')
    foreach ($kind in @('Source', 'Runtime')) {
        $assetPackage = & "$packagedRoot/build/package.ps1" -Kind $kind -OutputDirectory (Join-Path $fixture "assets-$kind")
        $assetZip = [IO.Compression.ZipFile]::OpenRead($assetPackage.FullName)
        try {
            $entry = $assetZip.GetEntry('UnixPS/.github/assets/screenshots/packaging-fixture.png')
            Assert-License ($null -ne $entry -and $entry.Length -eq $image.Length) "$kind retains curated documentation image bytes"
            Assert-License ($null -eq $assetZip.GetEntry('UnixPS/.github/assets/unselected.png') -and $null -eq $assetZip.GetEntry('UnixPS/.github/assets/screenshots/capture.txt')) "$kind excludes unselected raster assets and raw capture transcripts"
        } finally {
            $assetZip.Dispose()
        }
    }
    Remove-Item -LiteralPath (Join-Path $packagedRoot 'licenses/CC-BY-4.0.md')
    $caught = $false
    try {
        & "$packagedRoot/build/package.ps1" -OutputDirectory (Join-Path $fixture 'rejected') | Out-Null
    }
    catch {
        $caught = $_.Exception.Message -match 'Required package license/source file missing'
    }
    Assert-License $caught 'package builder rejects a payload missing a required license'
} finally {
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unsafe fixture cleanup'
    }
    # Windows scanners may briefly retain an extracted script after manifest inspection.
    for ($attempt = 0;$attempt -lt 10;$attempt++) {
        try {
            if (Test-Path -LiteralPath $resolved) {
                Remove-Item -LiteralPath $resolved -Recurse -Force -ErrorAction Stop
            }
            break
        }
        catch {
            if ($attempt -eq 9) {
                throw
            }
            Start-Sleep -Milliseconds 200
        }
    }
}
'Licensing and source-package checks completed.'
