# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
function Assert-Distribution($Condition, $Message) {
    if (-not $Condition) {
        throw $Message
    }
    "PASS: $Message"
}
$fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $fixture
try {
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $first = & "$root/build/package.ps1" -Kind Runtime -OutputDirectory (Join-Path $fixture 'one')
    $second = & "$root/build/package.ps1" -Kind Runtime -OutputDirectory (Join-Path $fixture 'two')
    Assert-Distribution ((Get-FileHash $first.FullName).Hash -eq (Get-FileHash $second.FullName).Hash) 'runtime archives are byte-reproducible on this host'
    $extracted = Join-Path $fixture 'extracted'
    [IO.Compression.ZipFile]::ExtractToDirectory($first.FullName, $extracted)
    $payload = Join-Path $extracted 'UnixPS'
    $manager = Join-Path $payload 'packaging/manage-package.ps1'
    Assert-Distribution (-not (Test-Path "$payload/tests") -and -not (Test-Path "$payload/build") -and -not (Test-Path "$payload/AGENTS.md") -and -not (Test-Path "$payload/docs/agents")) 'runtime payload excludes development infrastructure'
    Assert-Distribution (-not (Test-Path "$payload/.github/workflows")) 'runtime payload excludes Wiki publishing infrastructure'
    Assert-Distribution (-not (Test-Path "$payload/bootstrap.ps1")) 'runtime payload excludes the remote bootstrap entry point'
    Assert-Distribution ((Test-Path "$payload/LICENSE.md") -and (Test-Path "$payload/licenses/CC-BY-4.0.md") -and (Test-Path "$payload/native/coreutils-color.cs")) 'runtime includes complete licensing and native build source'
    Assert-Distribution ((Test-Path "$payload/native/graphics.cs") -and (Test-Path "$payload/private/sysinfo.ps1") -and (Test-Path "$payload/commands/system/sysinfo.ps1")) 'runtime includes lazy hardware reporting and DXGI build source'
    $installed = Join-Path $fixture ('installed '+[char]0x03bb)
    $activationProfile = Join-Path $fixture ('isolated-'+[char]0x03bb+'-profile.ps1')
    [IO.File]::WriteAllBytes($activationProfile, ([Text.UTF8Encoding]::new($true)).GetPreamble()+[Text.Encoding]::UTF8.GetBytes("# unrelated profile`r`n"))
    $before = [Convert]::ToBase64String([IO.File]::ReadAllBytes($activationProfile))
    & $manager -Action Install -Root $installed -WhatIf
    Assert-Distribution (-not (Test-Path $installed)) 'installation preview writes no package or profile'
    & $manager -Action Install -Root $installed
    Assert-Distribution ([Convert]::ToBase64String([IO.File]::ReadAllBytes($activationProfile)) -eq $before -and -not (Test-Path ($activationProfile+'.unixps.json'))) 'package installation does not activate a shell'
    & $manager -Action Install -Root $installed
    'PASS: identical package reinstall is idempotent'
    Remove-Item -LiteralPath (Join-Path $installed 'activate.ps1')
    & $manager -Action Install -Root $installed
    Assert-Distribution (Test-Path "$installed/activate.ps1") 'verified reinstall repairs a missing stable activation shim'
    Remove-Item -LiteralPath (Join-Path $installed 'state.json')
    & $manager -Action Install -Root $installed
    Assert-Distribution (Test-Path "$installed/state.json") 'an unselected intact version can be recovered by verified reinstall'
    $config = Join-Path $installed 'config.psd1'
    [IO.File]::WriteAllText($config, ([IO.File]::ReadAllText($config).Replace("Theme = 'Catppuccin'", "Theme = 'Nord'"))+"`n# owner configuration`n", [Text.UTF8Encoding]::new($false))
    $configBefore = [Convert]::ToBase64String([IO.File]::ReadAllBytes($config))
    & $manager -Action Activate -Root $installed -ProfilePath $activationProfile
    $addition = [Text.Encoding]::UTF8.GetBytes("# later unrelated profile edit`r`n")
    [IO.File]::AppendAllText($activationProfile, "# later unrelated profile edit`r`n", [Text.UTF8Encoding]::new($false))
    $before = [Convert]::ToBase64String(([Convert]::FromBase64String($before)+$addition))
    $activated = [Convert]::ToBase64String([IO.File]::ReadAllBytes($activationProfile))
    $activationProbe = Join-Path $fixture 'activation-probe.ps1'
    [IO.File]::WriteAllText($activationProbe, @'
param($InstallRoot)
& (Join-Path $InstallRoot 'activate.ps1')
$module=Get-Module UnixPS
if ((& $module { $script:ThemeInfo.Name }) -ne 'Nord') { throw 'External owner configuration was not loaded.' }
if (@(Get-Command -Module UnixPS).Count -lt 11) { throw 'Activation lost module command discovery.' }
if ((UnixPS\sysinfo --help | Out-String) -notmatch 'Usage:') { throw 'Packaged sysinfo help is unavailable.' }
if (& $module { $script:SysInfoLoaded }) { throw 'Packaged import/help initialized hardware reporting.' }
Remove-Module UnixPS
'PASS: installed activation loads separate owner configuration and real module exports'
'@, [Text.UTF8Encoding]::new($false))
    & (Get-Process -Id $PID).Path -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $activationProbe $installed
    if ($LASTEXITCODE) {
        throw 'Installed activation child failed.'
    }
    $upgrade = Join-Path $fixture 'upgrade'
    $null = New-Item -ItemType Directory -Path $upgrade
    Copy-Item -LiteralPath $payload -Destination $upgrade -Recurse
    $next = Join-Path $upgrade 'UnixPS'
    $manifestPath = Join-Path $next 'UnixPS.psd1'
    $current = Import-PowerShellDataFile $manifestPath
    $testVersion = '1.2.1' # Isolated upgrade fixture only; project stays 1.2.0.
    [IO.File]::WriteAllText($manifestPath, ([IO.File]::ReadAllText($manifestPath).Replace("ModuleVersion = '$($current.ModuleVersion)'", "ModuleVersion = '$testVersion'")))
    [IO.File]::WriteAllText((Join-Path $next 'version.txt'), $testVersion+"`n")
    $inventoryPath = Join-Path $next 'package.json'
    $inventory = Get-Content $inventoryPath -Raw | ConvertFrom-Json
    $inventory.Version = $testVersion
    foreach ($file in $inventory.Files) {
        $file.SHA256 = (Get-FileHash -LiteralPath (Join-Path $next $file.Path)).Hash.ToLowerInvariant()
    }
    [IO.File]::WriteAllText($inventoryPath, ($inventory | ConvertTo-Json -Depth 6))
    & "$next/packaging/manage-package.ps1" -Action Install -Root $installed
    Assert-Distribution ([Convert]::ToBase64String([IO.File]::ReadAllBytes($config)) -eq $configBefore) 'upgrade preserves owner configuration bytes'
    Assert-Distribution ([Convert]::ToBase64String([IO.File]::ReadAllBytes($activationProfile)) -eq $activated) 'upgrade leaves stable profile activation bytes unchanged'
    Assert-Distribution ((Get-Content "$installed/state.json" -Raw | ConvertFrom-Json).CurrentVersion -eq $testVersion) 'upgrade selects the new immutable payload'
    $lock = [IO.File]::Open((Join-Path $installed 'package.lock'), [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try {
        $caught = $false
        try {
            & $manager -Action Rollback -Root $installed
        } catch {
            $caught = $_.Exception.Message -match 'Another UnixPS package action'
        }
        Assert-Distribution $caught 'concurrent package mutation is rejected by the installation lock'
    } finally {
        $lock.Dispose()
    }
    & $manager -Action Rollback -Root $installed
    Assert-Distribution ((Get-Content "$installed/state.json" -Raw | ConvertFrom-Json).CurrentVersion -eq $current.ModuleVersion) 'rollback selects the previous retained payload'
    [IO.File]::WriteAllText((Join-Path $installed 'state.json'), '{invalid')
    & $manager -Action Recover -Root $installed
    Assert-Distribution ((Get-Content "$installed/state.json" -Raw | ConvertFrom-Json).CurrentVersion -eq $testVersion) 'recovery restores a valid saved version pointer'
    & $manager -Action Recover -Root $installed
    'PASS: recovery preserves its known-good backup'
    $lock = [IO.File]::Open((Join-Path $installed "versions/$testVersion/UnixPS.psm1"), [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::None)
    try {
        $caught = $false
        try {
            & $manager -Action Uninstall -Root $installed
        } catch {
            $caught = $true
        }
        Assert-Distribution ($caught -and (Test-Path "$installed/state.json") -and [Convert]::ToBase64String([IO.File]::ReadAllBytes($activationProfile)) -eq $activated -and (Test-Path "$installed/versions/$($current.ModuleVersion)/UnixPS.psd1")) 'locked payload preflight preserves profiles, state and all versions'
    } finally {
        $lock.Dispose()
    }
    & $manager -Action Uninstall -Root $installed
    Assert-Distribution ([Convert]::ToBase64String([IO.File]::ReadAllBytes($activationProfile)) -eq $before) 'uninstall restores original profile bytes'
    Assert-Distribution ([Convert]::ToBase64String([IO.File]::ReadAllBytes($config)) -eq $configBefore -and -not (Test-Path "$installed/state.json") -and @(Get-ChildItem "$installed/versions" -Directory).Count -eq 0) 'uninstall removes managed versions/state and preserves user configuration'
    $tampered = Join-Path $next 'LICENSE.md'
    [IO.File]::AppendAllText($tampered, 'tampered')
    $caught = $false
    try {
        & "$next/packaging/manage-package.ps1" -Action Install -Root (Join-Path $fixture 'rejected')
    } catch {
        $caught = $_.Exception.Message -match 'inventory mismatch'
    }
    Assert-Distribution $caught 'package installation rejects changed notice/source inventory'
    [IO.File]::WriteAllText($tampered, [IO.File]::ReadAllText((Join-Path $root 'LICENSE.md')), [Text.UTF8Encoding]::new($false))
    $inventory.Files[0].Path = '../escape.txt'
    [IO.File]::WriteAllText($inventoryPath, ($inventory | ConvertTo-Json -Depth 6))
    $caught = $false
    try {
        & "$next/packaging/manage-package.ps1" -Action Install -Root (Join-Path $fixture 'escape-rejected')
    } catch {
        $caught = $_.Exception.Message -match 'escapes its root'
    }
    Assert-Distribution ($caught -and -not (Test-Path (Join-Path $fixture 'escape-rejected'))) 'path-traversing package inventory is rejected before installation'
} finally {
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unsafe distribution fixture cleanup'
    }
    for ($attempt = 0;$attempt -lt 10;$attempt++) {
        try {
            Remove-Item -LiteralPath $resolved -Recurse -Force -ErrorAction Stop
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
'Distribution lifecycle checks completed.'
