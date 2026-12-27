# SPDX-License-Identifier: GPL-3.0-or-later
param([switch]$Extended)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$parseErrors = @()
Get-ChildItem -LiteralPath $root -Recurse -File | Where-Object {
    $_.Extension -in @('.ps1', '.psm1', '.psd1')
} | ForEach-Object {
    $tokens = $null
    $errors = $null
    $null = [System.Management.Automation.Language.Parser]::ParseFile($_.FullName, [ref]$tokens, [ref]$errors)
    $parseErrors += @($errors)
}
if ($parseErrors.Count) {
    $parseErrors | Format-List
    exit 1
}
$ErrorActionPreference = 'Continue'
$result = Invoke-Pester -Script @((Join-Path $PSScriptRoot 'UnixPS.Tests.ps1'), (Join-Path $PSScriptRoot 'Sysinfo.Tests.ps1')) -PassThru
if (-not $result -or $result.TotalCount -eq 0 -or $result.FailedCount) {
    exit 1
}
if ($Extended) {
    $hostPath = (Get-Process -Id $PID).Path
    foreach ($suite in @('integration', 'native-color', 'discovery-lifecycle', 'licensing', 'distribution', 'watch-native', 'watch-terminal', 'wiki-sync', 'wiki-workflow', 'bootstrap', 'release')) {
        & $hostPath -NoProfile -NonInteractive -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "$suite.ps1")
        if ($LASTEXITCODE) {
            exit $LASTEXITCODE
        }
    }
}
