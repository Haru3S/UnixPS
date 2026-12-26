# SPDX-License-Identifier: GPL-3.0-or-later
param([string]$CommandMode = '', [string]$ConfigurationPath = '')
Set-StrictMode -Version Latest
$script:AliasBridge = (Get-Variable -Name __UnixPSAliasBridge -Scope Global -ValueOnly)
Remove-Variable -Name __UnixPSAliasBridge -Scope Global
# Validate after consuming the caller bridge. Parameter-binding validation runs
# before the module body and would strand it, preventing the next valid import.
if ($CommandMode -notin @('', 'Unix', 'Native')) {
    throw 'UnixPS: CommandMode must be Unix or Native.'
}
$script:UnixPSRoot = $PSScriptRoot
$script:ConfigurationPath = $ConfigurationPath
$script:StartupTimings = [ordered]@{

}
$startupClock = [Diagnostics.Stopwatch]::StartNew()
foreach ($file in @('configuration', 'themes', 'arguments', 'terminal', 'formatting', 'native', 'watch', 'compatibility')) {
    . (Join-Path $PSScriptRoot "private/$file.ps1")
}
$script:StartupTimings.HelpersMs = $startupClock.Elapsed.TotalMilliseconds
$startupClock.Restart()
$script:RecordStartup = $true
try {
    $script:Config = Read-UnixPSConfiguration
} finally {
    $script:RecordStartup = $false
}
$script:StartupTimings.ConfigurationAndThemeMs = $startupClock.Elapsed.TotalMilliseconds
if ($CommandMode) {
    $script:Config.Compatibility.CommandMode = $CommandMode
}
$startupClock.Restart()
foreach ($folder in @('shell', 'system', 'process')) {
    $commandFiles = [IO.Directory]::GetFiles((Join-Path $PSScriptRoot "commands/$folder"), '*.ps1')
    [Array]::Sort($commandFiles, [StringComparer]::OrdinalIgnoreCase)
    foreach ($commandFile in $commandFiles) {
        . $commandFile
    }
}
$script:StartupTimings.CommandRegistrationMs = $startupClock.Elapsed.TotalMilliseconds
Export-ModuleMember -Function which, type, export, unset, free, lscpu, lsblk, lsusb, lspci, pgrep, watch, sysinfo
$startupClock.Restart()
Initialize-UnixPSCompatibility
$script:StartupTimings.CompatibilityMs = $startupClock.Elapsed.TotalMilliseconds
$ExecutionContext.SessionState.Module.OnRemove = {
    Restore-UnixPSCompatibility
}
