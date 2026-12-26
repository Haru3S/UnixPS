# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$manifest = Join-Path (Split-Path $PSScriptRoot -Parent) 'UnixPS.psd1'
function Assert-Discovery($Condition, $Message) {
    if (-not $Condition) {
        throw $Message
    }
    "PASS: $Message"
}
$original = Get-Alias type -Scope Global
try {
    foreach ($arguments in @(@('Invalid'), @('Native', (Join-Path $PSScriptRoot '.missing-configuration.psd1')))) {
        $caught = $false
        try { Import-Module $manifest -NoClobber -DisableNameChecking -ArgumentList $arguments -ErrorAction Stop }
        catch { $caught = $true }
        Assert-Discovery ($caught -and -not (Get-Variable __UnixPSAliasBridge -Scope Global -ErrorAction SilentlyContinue)) 'failed import rejects invalid input without stranding the session bridge'
    }
    Import-Module $manifest -NoClobber -DisableNameChecking -ArgumentList Native
    Assert-Discovery ((Get-Module UnixPS).ExportedCommands.Count -eq 12) 'a valid import recovers after failed initialization'
    Remove-Module UnixPS
    Import-Module $manifest -NoClobber -DisableNameChecking
    $expected = if ($PSVersionTable.PSVersion.Major -le 5) {
        11
    } else {
        12
    }
    Assert-Discovery (@(Get-Command -Module UnixPS).Count -eq $expected -and (Get-Module UnixPS).ExportedCommands.Count -eq 12) 'ordinary Unix import exposes conventional module functions'
    Import-Module $manifest -Force -NoClobber -DisableNameChecking
    Assert-Discovery (@(Get-Command -Module UnixPS).Count -eq $expected) 'Force reimport preserves discovery and consumes the session bridge'
    Remove-Module UnixPS
    Assert-Discovery ((Get-Alias type).Definition -eq $original.Definition -and (Get-Alias type).Options -eq $original.Options) 'unload restores built-in alias definition/options'
    function global:free {
        'caller-owned free'
    }
    try {
        Import-Module $manifest -NoClobber -DisableNameChecking
        Assert-Discovery ((UnixPS\free --help | Out-String) -match 'Usage:') 'a caller function conflict retains module-qualified invocation'
        Assert-Discovery ((Get-Command free).CommandType -eq 'Alias' -and (Get-Command free).ResolvedCommand.ModuleName -eq 'UnixPS') 'Unix precedence masks an existing function without overwriting it'
        Remove-Module UnixPS
        Assert-Discovery ((free) -eq 'caller-owned free') 'caller function survives unload'
    } finally {
        Remove-Item Function:\free -Force -ErrorAction SilentlyContinue
    }
    Import-Module $manifest -NoClobber -DisableNameChecking
    Set-Alias type Get-Date -Scope Global -Option $original.Options -Force
    Remove-Module UnixPS
    Assert-Discovery ((Get-Alias type).Definition -eq 'Get-Date') 'unload preserves later user alias edits'
    Set-Alias type $original.Definition -Scope Global -Option $original.Options -Force
    Import-Module $manifest -NoClobber -DisableNameChecking -ArgumentList Native
    Assert-Discovery ((Get-Alias type).Definition -eq $original.Definition -and (Get-Alias ls).Definition -eq 'Get-ChildItem') 'Native precedence retains standard aliases'
} finally {
    Remove-Module UnixPS -ErrorAction SilentlyContinue
    Set-Alias type $original.Definition -Scope Global -Option $original.Options -Force
}
'Discovery lifecycle checks completed.'
