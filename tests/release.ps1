# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$fixture = Join-Path $PSScriptRoot ('.tmp-release-' + [guid]::NewGuid().ToString('N'))
$version = (Import-PowerShellDataFile "$root/UnixPS.psd1").ModuleVersion
$checks = 0
function Assert([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw $Message }
    $script:checks++
}
function gh {
    $global:UnixPSReleaseCalls.Add(($args -join ' '))
    $global:LASTEXITCODE = 0
    if ($args[0] -eq 'api') {
        if ($global:UnixPSReleaseScenario -eq 'api-failure') { $global:LASTEXITCODE = 22; return }
        if ($global:UnixPSReleaseScenario -eq 'existing') { return '[[{"tag_name":"v'+$version+'"}]]' }
        return '[[]]'
    }
    if ($args[0] -eq 'release' -and $args[1] -eq 'create') {
        if ($global:UnixPSReleaseScenario -eq 'upload-failure') { $global:LASTEXITCODE = 1 }
        return
    }
    if ($args[0] -eq 'release' -and $args[1] -eq 'edit') { return }
    throw 'Unexpected release API operation.'
}
$savedTag = $env:RELEASE_TAG
$savedRepo = $env:GH_REPO
try {
    $null = New-Item -ItemType Directory $fixture
    $one = @(& "$root/build/release.ps1" -Tag "v$version" -OutputDirectory "$fixture/one")
    $two = @(& "$root/build/release.ps1" -Tag "v$version" -OutputDirectory "$fixture/two")
    Assert ($one.Count -eq 3 -and $two.Count -eq 3) 'Release did not produce exactly three assets.'
    foreach ($file in $one) {
        Assert ((Get-FileHash $file.FullName).Hash -eq (Get-FileHash (Join-Path "$fixture/two" $file.Name)).Hash) 'Release is not reproducible on this host.'
    }
    $lines = [IO.File]::ReadAllLines("$fixture/one/SHA256SUMS.txt")
    Assert ($lines.Count -eq 2) 'Checksum entry count is wrong.'
    foreach ($line in $lines) {
        Assert ($line -cmatch '^([a-f0-9]{64})  (UnixPS-[0-9]+\.[0-9]+\.[0-9]+-(source|runtime)\.zip)$') 'Checksum format is wrong.'
        Assert ((Get-FileHash (Join-Path "$fixture/one" $Matches[2])).Hash.ToLowerInvariant() -ceq $Matches[1]) 'Published checksum does not match archive.'
    }
    $failed = $false
    try { & "$root/build/release.ps1" -Tag 'v0.0.0' -OutputDirectory "$fixture/mismatch" | Out-Null } catch { $failed = $true }
    Assert ($failed -and -not (Test-Path "$fixture/mismatch")) 'Tag mismatch wrote release output.'
    $hash = (Get-FileHash "$fixture/one/SHA256SUMS.txt").Hash
    $failed = $false
    try { & "$root/build/release.ps1" -Tag "v$version" -OutputDirectory "$fixture/one" | Out-Null } catch { $failed = $true }
    Assert ($failed -and (Get-FileHash "$fixture/one/SHA256SUMS.txt").Hash -eq $hash) 'Existing artifacts were overwritten.'
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $source = [IO.Compression.ZipFile]::OpenRead("$fixture/one/UnixPS-$version-source.zip")
    try {
        foreach ($name in @('bootstrap.ps1', 'build/release.ps1', '.github/workflows/release.yml', '.github/workflows/wiki.yml', 'tests/bootstrap.ps1', 'tests/release.ps1')) {
            Assert ($null -ne $source.GetEntry("UnixPS/$name")) "Source lacks $name."
        }
    } finally { $source.Dispose() }
    [IO.Compression.ZipFile]::ExtractToDirectory("$fixture/one/UnixPS-$version-source.zip", "$fixture/extracted")
    [IO.File]::WriteAllText("$fixture/extracted/UnixPS/version.txt", '0.0.0')
    $failed = $false
    try { & "$fixture/extracted/UnixPS/build/release.ps1" -Tag "v$version" -OutputDirectory "$fixture/invalid-version" | Out-Null } catch { $failed = $true }
    Assert ($failed -and -not (Test-Path "$fixture/invalid-version")) 'Version.txt mismatch was not refused before output.'
    # Exercise the actual publication script with an in-memory CLI double. No
    # token is needed and gh never contacts GitHub from these fixture scenarios.
    $lines = [IO.File]::ReadAllLines("$root/.github/workflows/release.yml")
    $index = [array]::LastIndexOf($lines, '              run: |')
    if ($index -lt 0) { throw 'Publication script was not found.' }
    $body = ($lines[($index+1)..($lines.Length-1)] | ForEach-Object { if ($_.Length) { $_.Substring(18) } }) -join "`n"
    $publish = [scriptblock]::Create($body)
    $env:RELEASE_TAG = "v$version"
    $env:GH_REPO = 'Haru3S/UnixPS'
    foreach ($scenario in @('api-failure', 'existing', 'upload-failure', 'success')) {
        $global:UnixPSReleaseScenario = $scenario
        $global:UnixPSReleaseCalls = [Collections.Generic.List[string]]::new()
        $failed = $false
        try { & $publish } catch { $failed = $true }
        Assert ($failed -eq ($scenario -ne 'success')) "Publication outcome is wrong for $scenario."
        $creates = @($global:UnixPSReleaseCalls | Where-Object { $_ -like 'release create *' })
        $edits = @($global:UnixPSReleaseCalls | Where-Object { $_ -like 'release edit *' })
        Assert ($creates.Count -eq [int]($scenario -in @('upload-failure', 'success'))) 'Existing release/API failure still attempted creation.'
        Assert ($edits.Count -eq [int]($scenario -eq 'success')) 'Incomplete draft was published.'
        if ($creates.Count) { Assert ($creates[0] -match '--draft' -and $creates[0] -match '--verify-tag' -and $creates[0] -notmatch '--clobber') 'Release creation omitted protections.' }
    }
    Write-Output "Release validation: $checks checks passed on $($PSVersionTable.PSVersion). Publication used an in-memory CLI double only."
} catch {
    Write-Output ($_ | Out-String)
    throw
} finally {
    $env:RELEASE_TAG = $savedTag
    $env:GH_REPO = $savedRepo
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
