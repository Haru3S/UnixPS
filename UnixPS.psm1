# SPDX-License-Identifier: GPL-3.0-or-later
param([ValidateSet('', 'Unix', 'Native')][string]$CommandMode = '')
Set-StrictMode -Version Latest
$script:AliasBridge = (Get-Variable -Name __UnixPSAliasBridge -Scope Global -ValueOnly)
Remove-Variable -Name __UnixPSAliasBridge -Scope Global
$script:UnixPSRoot = $PSScriptRoot
foreach ($file in @('configuration', 'themes', 'arguments', 'terminal', 'formatting', 'native', 'compatibility')) {
    . (Join-Path $PSScriptRoot "private/$file.ps1")
}
$script:Config = Read-UnixPSConfiguration
if ($CommandMode) { $script:Config.Compatibility.CommandMode = $CommandMode }
foreach ($folder in @('shell', 'system', 'process')) {
    Get-ChildItem (Join-Path $PSScriptRoot "commands/$folder") -Filter '*.ps1' | ForEach-Object { . $_.FullName }
}
Export-ModuleMember -Function which,type,export,unset,free,lscpu,lsblk,lsusb,lspci,pgrep,watch
Initialize-UnixPSCompatibility
$ExecutionContext.SessionState.Module.OnRemove = { Restore-UnixPSCompatibility }
