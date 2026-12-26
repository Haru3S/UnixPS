# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding(SupportsShouldProcess)]
param([string]$ProfilePath = $PROFILE.CurrentUserCurrentHost, [string]$ActivationScript)
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'private/profile.ps1')
$target = Resolve-UnixPSProfilePath $ProfilePath
$statePath = $target+'.unixps.json'
$entryPoint = if ($ActivationScript) {
    [IO.Path]::GetFullPath($ActivationScript)
} else {
    Join-Path $PSScriptRoot 'UnixPS.psd1'
}
if (-not (Test-Path -LiteralPath $statePath)) {
    return
}
if ((Get-Item -LiteralPath $statePath -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
    throw 'Linked installation state is unsupported.'
}
$state = [IO.File]::ReadAllText($statePath) | ConvertFrom-Json
if ($state.Version -ne 1 -or $state.Module -ne $entryPoint) {
    throw 'Unrecognized UnixPS installation state.'
}
if (-not (Test-Path -LiteralPath $target)) {
    throw 'Profile is missing; installation state retained for manual review.'
}
$block = [Convert]::FromBase64String($state.Block)
if (-not $block.Length) {
    throw 'Invalid empty installation block.'
}
$bytes = [IO.File]::ReadAllBytes($target)
$index = Find-UnixPSBytes $bytes $block
if ($index -lt 0) {
    throw 'UnixPS block was edited; profile and state left intact for manual review.'
}
$remaining = [byte[]]::new($bytes.Length-$block.Length)
[Array]::Copy($bytes, 0, $remaining, 0, $index)
[Array]::Copy($bytes, $index+$block.Length, $remaining, $index, $bytes.Length-$index-$block.Length)
if ($PSCmdlet.ShouldProcess($target, 'Remove recorded UnixPS import block')) {
    if (-not $state.Existed -and -not $remaining.Length) {
        Remove-Item -LiteralPath $target
    }
    else {
        Write-UnixPSProfileBytes $target $remaining
    }
    Remove-Item -LiteralPath $statePath
}
