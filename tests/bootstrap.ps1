# SPDX-License-Identifier: GPL-3.0-or-later
# Real bootstrap entry points, real ZIPs and real lifecycle actions; only HTTP,
# dependency discovery and the consent prompt are doubled. No live profile writes.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path $PSScriptRoot ('.tmp-bootstrap-' + [guid]::NewGuid().ToString('N'))
$encoding = [Text.UTF8Encoding]::new($false)
$originalEnvironment = @{}
foreach ($name in @('LOCALAPPDATA', 'TEMP', 'TMP')) { $originalEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
$originalProfile = $global:PROFILE
$originalProtocol = [Net.ServicePointManager]::SecurityProtocol
$checks = 0
$global:UnixPSFixtureDependency = $true
$global:UnixPSFixtureConsent = 'n'
$global:UnixPSFixtureWingetAvailable = $true
$global:UnixPSFixtureScenario = ''
$global:UnixPSFixtureRequests = [Collections.Generic.List[string]]::new()
function Assert([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
    $script:checks++
}
function Get-ChildItem {
    param([string]$LiteralPath, [string]$Path, [switch]$Force, [switch]$Recurse, [switch]$File, [string]$ErrorAction)
    $target = if ($LiteralPath) { $LiteralPath } else { $Path }
    if ($target -match '^HK(CU|LM):') { return }
    $arguments = @{} + $PSBoundParameters
    Microsoft.PowerShell.Management\Get-ChildItem @arguments
}
function Get-Command {
    param([string]$Name, $CommandType, [switch]$All, [string]$ErrorAction)
    if ($Name -eq 'ls.exe') {
        if ($global:UnixPSFixtureDependency -or (Test-Path -LiteralPath "$fixture/consented")) {
            return [pscustomobject]@{ Source = "$fixture/coreutils/ls.exe" }
        }
        return
    }
    if ($Name -eq 'winget.exe') {
        if ($global:UnixPSFixtureWingetAvailable) { return [pscustomobject]@{ Source = "$fixture/winget.ps1" } }
        return
    }
    Microsoft.PowerShell.Core\Get-Command @PSBoundParameters
}
function Read-Host {
    param($Prompt)
    return $global:UnixPSFixtureConsent
}
function Invoke-RestMethod {
    param([string]$Uri)
    if ($Uri -cne 'https://raw.githubusercontent.com/Haru3S/UnixPS/main/bootstrap.ps1') { throw 'Unexpected bootstrap request.' }
    return [IO.File]::ReadAllText((Join-Path $root 'bootstrap.ps1'))
}
function Invoke-WebRequest {
    param([uri]$Uri, [string]$OutFile, [switch]$PassThru, [switch]$UseBasicParsing, [int]$MaximumRedirection,
        [int]$TimeoutSec, [string]$UserAgent, $Headers, [string]$ErrorAction)
    $global:UnixPSFixtureRequests.Add($Uri.AbsoluteUri)
    if ($global:UnixPSFixtureScenario -eq 'network') { throw 'Fixture network failure.' }
    if ($global:UnixPSFixtureScenario -eq 'redirect') {
        return [pscustomobject]@{ StatusCode = 302; Headers = @{ Location = 'https://untrusted.example/payload' } }
    }
    if ($global:UnixPSFixtureScenario -eq 'redirect-loop') {
        return [pscustomobject]@{ StatusCode = 302; Headers = @{ Location = $Uri.AbsoluteUri } }
    }
    if ($Uri.Host -eq 'api.github.com') {
        if ($global:UnixPSFixtureScenario -eq 'no-release') { throw 'Fixture 404.' }
        [IO.File]::WriteAllText($OutFile, ($global:UnixPSFixtureRelease | ConvertTo-Json -Depth 8), $encoding)
    } elseif ($Uri.AbsoluteUri -eq $global:UnixPSFixtureRelease.assets[0].browser_download_url) {
        if ($global:UnixPSFixtureScenario -eq 'good-redirect') {
            return [pscustomobject]@{ StatusCode = 302; Headers = @{ Location = 'https://release-assets.githubusercontent.com/fixture/runtime.zip?fixture=1' } }
        }
        if ($global:UnixPSFixtureScenario -eq 'download') {
            [IO.File]::WriteAllText($OutFile, 'partial download')
            throw 'Fixture interrupted download.'
        }
        [IO.File]::Copy($global:UnixPSFixtureRuntimePath, $OutFile)
    } elseif ($Uri.Host -eq 'release-assets.githubusercontent.com' -and $global:UnixPSFixtureScenario -eq 'good-redirect') {
        [IO.File]::Copy($global:UnixPSFixtureRuntimePath, $OutFile)
    } elseif ($Uri.AbsoluteUri -eq $global:UnixPSFixtureRelease.assets[1].browser_download_url) {
        [IO.File]::WriteAllText($OutFile, $global:UnixPSFixtureChecksums, $encoding)
    } else { throw 'Unexpected network destination.' }
    return [pscustomobject]@{ StatusCode = 200; Headers = @{} }
}
function Set-Release([string]$Version, [string]$Mutation = '') {
    $directory = Join-Path $fixture ('release-' + [guid]::NewGuid().ToString('N'))
    $null = New-Item -ItemType Directory $directory
    $payload = Join-Path $directory 'UnixPS'
    Copy-Item -LiteralPath "$fixture/base/UnixPS" -Destination $payload -Recurse
    $manifestPath = Join-Path $payload 'UnixPS.psd1'
    $text = [IO.File]::ReadAllText($manifestPath).Replace("ModuleVersion = '$currentVersion'", "ModuleVersion = '$Version'")
    [IO.File]::WriteAllText($manifestPath, $text, $encoding)
    [IO.File]::WriteAllText((Join-Path $payload 'version.txt'), $Version+"`n", $encoding)
    $inventoryPath = Join-Path $payload 'package.json'
    $inventory = [IO.File]::ReadAllText($inventoryPath) | ConvertFrom-Json
    $inventory.Version = $Version
    foreach ($file in $inventory.Files) { $file.SHA256 = (Get-FileHash -LiteralPath (Join-Path $payload $file.Path)).Hash.ToLowerInvariant() }
    if ($Mutation -eq 'inventory') { $inventory.Files[0].SHA256 = '0' * 64 }
    if ($Mutation -eq 'version') { $inventory.Version = '99.0.0' }
    if ($Mutation -eq 'required') {
        $inventory.Files = @($inventory.Files | Where-Object Path -ne 'packaging/manage-package.ps1')
        Remove-Item -LiteralPath (Join-Path $payload 'packaging/manage-package.ps1')
    }
    [IO.File]::WriteAllText($inventoryPath, ($inventory | ConvertTo-Json -Depth 6), $encoding)
    $name = "UnixPS-$Version-runtime.zip"
    $global:UnixPSFixtureRuntimePath = Join-Path $directory $name
    # Framework CreateFromDirectory uses backslashes; actual UnixPS archives use
    # canonical slash paths on both hosts, so fixtures must follow that format.
    $zip = [IO.Compression.ZipFile]::Open($global:UnixPSFixtureRuntimePath, [IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in Microsoft.PowerShell.Management\Get-ChildItem -LiteralPath $payload -File -Recurse -Force) {
            $name = 'UnixPS/' + $file.FullName.Substring($payload.Length+1).Replace('\', '/')
            $entry = $zip.CreateEntry($name)
            $inputStream = [IO.File]::OpenRead($file.FullName)
            try {
                $outputStream = $entry.Open()
                try { $inputStream.CopyTo($outputStream) } finally { $outputStream.Dispose() }
            } finally { $inputStream.Dispose() }
        }
    } finally { $zip.Dispose() }
    $name = "UnixPS-$Version-runtime.zip"
    if ($Mutation -in @('traversal', 'unlisted', 'duplicate', 'link', 'reserved')) {
        $zip = [IO.Compression.ZipFile]::Open($global:UnixPSFixtureRuntimePath, [IO.Compression.ZipArchiveMode]::Update)
        try {
            $entryName = switch ($Mutation) {
                'traversal' { 'UnixPS/../escape.txt' }
                'unlisted' { 'UnixPS/Unexpected.txt' }
                'duplicate' { 'UnixPS/LICENSE.MD' }
                'link' { 'UnixPS/linked.txt' }
                'reserved' { 'UnixPS/COM' + [char]0x00b9 + '.txt' }
            }
            $entry = $zip.CreateEntry($entryName)
            if ($Mutation -eq 'link') { $entry.ExternalAttributes = -1610612736 }
        } finally { $zip.Dispose() }
    }
    $hash = (Get-FileHash -LiteralPath $global:UnixPSFixtureRuntimePath).Hash.ToLowerInvariant()
    if ($Mutation -eq 'checksum') { $hash = '0' * 64 }
    $global:UnixPSFixtureChecksums = "$hash  $name`n$('0' * 64)  UnixPS-$Version-source.zip`n"
    $prefix = "https://github.com/Haru3S/UnixPS/releases/download/v$Version/"
    $global:UnixPSFixtureRelease = [pscustomobject]@{
        tag_name = "v$Version"; draft = $false; prerelease = $false
        assets = @(
            [pscustomobject]@{ name = $name; state = 'uploaded'; size = (Get-Item $global:UnixPSFixtureRuntimePath).Length; browser_download_url = $prefix+$name },
            [pscustomobject]@{ name = 'SHA256SUMS.txt'; state = 'uploaded'; size = $encoding.GetByteCount($global:UnixPSFixtureChecksums); browser_download_url = $prefix+'SHA256SUMS.txt' }
        )
    }
}
function Install-Fixture([string]$InstallRoot, [string]$Version, [switch]$NoActivate, [switch]$Pipeline, [switch]$NonInteractive, [string]$Failure) {
    $global:UnixPSFixtureRequests.Clear()
    $parameters = @{ Root = $InstallRoot; ProfilePath = $global:PROFILE.CurrentUserCurrentHost }
    if ($Version) { $parameters.Version = $Version }
    if ($NoActivate) { $parameters.NoActivate = $true }
    if ($NonInteractive) { $parameters.NonInteractive = $true }
    $caught = $null
    $output = @()
    try {
        $output = @(if ($Pipeline) {
            irm https://raw.githubusercontent.com/Haru3S/UnixPS/main/bootstrap.ps1 | iex 6>&1
        } else { & (Join-Path $root 'bootstrap.ps1') @parameters 6>&1 })
    } catch { $caught = $_ }
    if ($Failure) {
        Assert ($null -ne $caught -and $caught.Exception.Message -match $Failure) "Expected failure '$Failure', received '$caught'."
        Assert ($global:LASTEXITCODE -eq 1) 'Failure status was not 1.'
        Assert (-not (($output | Out-String) -match 'installed successfully')) 'Partial failure reported success.'
    } else {
        if ($caught) { throw $caught }
        Assert ($global:LASTEXITCODE -eq 0) 'Success status was not 0.'
    }
    Assert (@(Microsoft.PowerShell.Management\Get-ChildItem "$fixture/temp" -Filter 'UnixPS-install-*').Count -eq 0) 'Temporary download directory leaked.'
    Assert ([Net.ServicePointManager]::SecurityProtocol -eq $originalProtocol) 'Process TLS settings were not restored.'
}
try {
    $null = New-Item -ItemType Directory -Path $fixture, "$fixture/temp", "$fixture/coreutils", "$fixture/appdata"
    $env:LOCALAPPDATA = "$fixture/appdata"
    $env:TEMP = "$fixture/temp"
    $env:TMP = "$fixture/temp"
    $global:PROFILE = [pscustomobject]@{ CurrentUserCurrentHost = "$fixture/fixture-profile.ps1" }
    [IO.File]::WriteAllText($global:PROFILE.CurrentUserCurrentHost, "# Existing profile`r`n", $encoding)
    $source = '[assembly: System.Reflection.AssemblyProduct("coreutils")] public class Fixture { public static void Main() {} }'
    [IO.File]::WriteAllText("$fixture/fixture.cs", $source, $encoding)
    $compiler = Join-Path ([Environment]::GetFolderPath('Windows')) 'Microsoft.NET/Framework64/v4.0.30319/csc.exe'
    $fixtureExecutable = [IO.Path]::GetFullPath("$fixture/coreutils/ls.exe")
    $fixtureSource = [IO.Path]::GetFullPath("$fixture/fixture.cs")
    & $compiler /nologo /target:exe "/out:$fixtureExecutable" $fixtureSource
    if ($LASTEXITCODE) { throw 'Could not compile dependency metadata fixture.' }
    [IO.File]::WriteAllText("$fixture/winget.ps1", "[IO.File]::WriteAllText('$($fixture.Replace("'", "''"))/consented','yes'); `$global:LASTEXITCODE=0`n", $encoding)
    $package = & "$root/build/package.ps1" -Kind Runtime -OutputDirectory "$fixture/package"
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [IO.Compression.ZipFile]::ExtractToDirectory($package.FullName, "$fixture/base")
    $currentVersion = (Import-PowerShellDataFile "$root/UnixPS.psd1").ModuleVersion
    $installed = "$fixture/appdata/UnixPS"
    Set-Release $currentVersion
    Install-Fixture $installed -Pipeline
    Assert ((Get-Content "$installed/state.json" -Raw | ConvertFrom-Json).CurrentVersion -eq $currentVersion) 'Single-command invocation did not install.'
    Assert ((Get-Content $global:PROFILE.CurrentUserCurrentHost -Raw).StartsWith('# Existing profile')) 'Existing profile was lost.'
    Assert (-not (Get-Module UnixPS)) 'Installer unexpectedly activated current session.'
    [IO.File]::AppendAllText("$installed/config.psd1", "`n# preserved fixture configuration`n")
    $configHash = (Get-FileHash "$installed/config.psd1").Hash
    $profileHash = (Get-FileHash $global:PROFILE.CurrentUserCurrentHost).Hash
    Install-Fixture $installed -Pipeline
    Assert ((Get-FileHash "$installed/config.psd1").Hash -eq $configHash) 'Repeated install changed configuration.'
    Assert ((Get-FileHash $global:PROFILE.CurrentUserCurrentHost).Hash -eq $profileHash) 'Repeated install changed profile.'
    Install-Fixture $installed -Version $currentVersion -NoActivate
    Assert ($global:UnixPSFixtureRequests[0].EndsWith("/tags/v$currentVersion")) 'Explicit version did not select tag endpoint.'
    Assert ((Get-FileHash $global:PROFILE.CurrentUserCurrentHost).Hash -eq $profileHash) 'NoActivate changed an existing profile.'
    $upgrade = "$fixture/upgrade"
    Set-Release '1.0.0'
    Install-Fixture $upgrade -Version '1.0.0' -NoActivate
    [IO.File]::AppendAllText("$upgrade/config.psd1", "`n# Upgrade configuration`n")
    $upgradeConfig = (Get-FileHash "$upgrade/config.psd1").Hash
    Set-Release $currentVersion
    Install-Fixture $upgrade -NoActivate
    Assert ((Get-Content "$upgrade/state.json" -Raw | ConvertFrom-Json).PreviousVersion -eq '1.0.0') 'Upgrade lost rollback pointer.'
    Assert ((Get-FileHash "$upgrade/config.psd1").Hash -eq $upgradeConfig) 'Upgrade lost configuration.'
    Set-Release '1.0.0'
    Install-Fixture $upgrade -Version '1.0.0' -NoActivate -Failure 'downgrade'
    Install-Fixture $upgrade -NoActivate -Failure 'downgrade'
    Assert ((Get-Content "$upgrade/state.json" -Raw | ConvertFrom-Json).CurrentVersion -eq $currentVersion) 'Downgrade changed selection.'
    Set-Release $currentVersion
    [IO.File]::WriteAllText("$upgrade/state.json", 'invalid state')
    Install-Fixture $upgrade -NoActivate -Failure 'failed'
    & "$upgrade/versions/$currentVersion/packaging/manage-package.ps1" -Root $upgrade -Action Recover
    Install-Fixture $upgrade -NoActivate
    [IO.File]::AppendAllText("$upgrade/versions/$currentVersion/LICENSE.md", 'Edited payload')
    Install-Fixture $upgrade -NoActivate -Failure 'Existing version differs'
    foreach ($mutation in @('checksum', 'inventory', 'version', 'traversal', 'unlisted', 'duplicate', 'link', 'required')) {
        Set-Release $currentVersion $mutation
        $rejected = "$fixture/rejected-$mutation"
        Install-Fixture $rejected -NoActivate -Failure 'checksum|inventory|mismatch|Unsafe|Unexpected|Duplicate|Linked|required file'
        Assert (-not (Test-Path $rejected)) "Invalid $mutation payload reached installation."
    }
    Set-Release $currentVersion 'reserved'
    Install-Fixture "$fixture/reserved-path" -NoActivate -Failure 'Unsafe runtime archive path'
    Set-Release $currentVersion
    $global:UnixPSFixtureRelease.prerelease = $true
    Install-Fixture "$fixture/prerelease" -NoActivate -Failure 'published stable'
    Set-Release $currentVersion
    $global:UnixPSFixtureRelease.draft = $true
    Install-Fixture "$fixture/draft" -NoActivate -Failure 'published stable'
    Set-Release $currentVersion
    $global:UnixPSFixtureRelease.tag_name = 'invalid'
    Install-Fixture "$fixture/invalid-metadata" -NoActivate -Failure 'published stable'
    Set-Release $currentVersion
    $global:UnixPSFixtureRelease.assets[0].name = 'Unexpected.zip'
    Install-Fixture "$fixture/missing-asset" -NoActivate -Failure 'Missing or invalid release asset'
    Set-Release $currentVersion
    $global:UnixPSFixtureRelease.assets[1].name = 'missing-checksum.txt'
    Install-Fixture "$fixture/missing-checksum" -NoActivate -Failure 'Missing or invalid release asset'
    Set-Release $currentVersion
    $global:UnixPSFixtureChecksums = $global:UnixPSFixtureChecksums.Replace('  ', ' ')
    $global:UnixPSFixtureRelease.assets[1].size = $encoding.GetByteCount($global:UnixPSFixtureChecksums)
    Install-Fixture "$fixture/invalid-checksum" -NoActivate -Failure 'Invalid published checksum'
    Set-Release $currentVersion
    $global:UnixPSFixtureRelease.assets[1].browser_download_url = 'https://untrusted.example/SHA256SUMS.txt'
    Install-Fixture "$fixture/bad-asset" -NoActivate -Failure 'Missing or invalid release asset'
    Set-Release $currentVersion
    foreach ($scenario in @('network', 'no-release', 'download', 'redirect', 'redirect-loop')) {
        $global:UnixPSFixtureScenario = $scenario
        Install-Fixture "$fixture/failed-$scenario" -NoActivate -Failure 'download failed|approved GitHub|Too many'
    }
    $global:UnixPSFixtureScenario = 'good-redirect'
    Install-Fixture "$fixture/redirected" -NoActivate
    Assert (@($global:UnixPSFixtureRequests | Where-Object { $_ -like 'https://release-assets.githubusercontent.com/*' }).Count -eq 1) 'Legitimate GitHub redirect was not followed.'
    $global:UnixPSFixtureScenario = ''
    $global:UnixPSFixtureDependency = $false
    Install-Fixture "$fixture/noninteractive-dependency" -NoActivate -NonInteractive -Failure 'Microsoft Coreutils is required'
    $global:UnixPSFixtureWingetAvailable = $false
    Install-Fixture "$fixture/no-winget" -NoActivate -Failure 'Microsoft Coreutils is required'
    $global:UnixPSFixtureWingetAvailable = $true
    Install-Fixture "$fixture/no-dependency" -NoActivate -Failure 'declined'
    Assert ($global:UnixPSFixtureRequests.Count -eq 0) 'Missing dependency still downloaded release.'
    Assert (-not (Test-Path "$fixture/consented")) 'Declined dependency was installed.'
    $global:UnixPSFixtureConsent = 'y'
    Install-Fixture "$fixture/consent-install" -NoActivate
    Assert (Test-Path "$fixture/consented") 'Consent did not invoke dependency installer fixture.'
    $global:UnixPSFixtureDependency = $true
    Install-Fixture ($fixture + '/space ' + [char]0x03bb) -NoActivate
    $external = Join-Path $fixture 'external'
    $link = Join-Path $fixture 'linked-root'
    $null = New-Item -ItemType Directory $external
    $null = New-Item -ItemType Junction -Path $link -Target $external
    try {
        Install-Fixture "$link/UnixPS" -NoActivate -Failure 'Linked installation'
        Assert (-not (Test-Path "$external/UnixPS")) 'Linked ancestor received installed files.'
    } finally { [IO.Directory]::Delete($link) }
    $locked = "$fixture/locked"
    $null = New-Item -ItemType Directory $locked
    $handle = [IO.File]::Open("$locked/package.lock", [IO.FileMode]::Create, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    try { Install-Fixture $locked -NoActivate -Failure 'lock' } finally { $handle.Dispose() }
    Install-Fixture $locked -NoActivate
    $badProfile = "$fixture/bad-profile.ps1"
    [IO.File]::WriteAllText($badProfile, '# BEGIN UnixPS unmanaged', $encoding)
    $global:PROFILE = [pscustomobject]@{ CurrentUserCurrentHost = $badProfile }
    Install-Fixture "$fixture/activation-failure" -Failure 'unmanaged'
    Assert ([IO.File]::ReadAllText($badProfile) -eq '# BEGIN UnixPS unmanaged') 'Failed activation changed the profile.'
    Install-Fixture "$fixture/activation-failure" -NoActivate
    $info = [Diagnostics.ProcessStartInfo]::new()
    $info.FileName = (Get-Process -Id $PID).Path
    $info.Arguments = '-NoProfile -NonInteractive -File "' + (Join-Path $root 'bootstrap.ps1') + '" -Version invalid -NoActivate -Root "' + $fixture + '\invalid-process"'
    $info.UseShellExecute = $false
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $process = [Diagnostics.Process]::Start($info)
    try {
        $text = $process.StandardOutput.ReadToEnd() + $process.StandardError.ReadToEnd()
        $process.WaitForExit()
        Assert ($process.ExitCode -eq 1 -and $text -match 'stable MAJOR.MINOR.PATCH') 'Script-file process did not return failure status 1.'
    } finally { $process.Dispose() }
    Write-Output "Bootstrap validation: $checks checks passed on $($PSVersionTable.PSVersion). Fixture HTTP and dependency installation only; no hosted release validation."
} catch {
    Write-Output ($_ | Out-String)
    throw
} finally {
    $global:PROFILE = $originalProfile
    foreach ($name in $originalEnvironment.Keys) { [Environment]::SetEnvironmentVariable($name, $originalEnvironment[$name], 'Process') }
    $full = [IO.Path]::GetFullPath($fixture)
    if ($full.StartsWith($PSScriptRoot+'\', [StringComparison]::OrdinalIgnoreCase) -and (Test-Path -LiteralPath $full)) {
        for ($attempt = 0; $attempt -lt 20; $attempt++) {
            try {
                Remove-Item -LiteralPath $full -Recurse -Force
                break
            } catch {
                if ($attempt -eq 19) { throw }
                Start-Sleep -Milliseconds 250
            }
        }
    }
}
