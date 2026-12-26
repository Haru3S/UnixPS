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
if (-not (Test-Path -LiteralPath $entryPoint -PathType Leaf)) {
    throw 'UnixPS activation entry point is missing.'
}
if (Test-Path -LiteralPath $statePath) {
    if ((Get-Item -LiteralPath $statePath -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw 'Linked installation state is unsupported.'
    }
    $state = [IO.File]::ReadAllText($statePath) | ConvertFrom-Json
    if ($state.Version -ne 1) {
        throw 'Unrecognized UnixPS installation state.'
    }
    if ($state.Module -ne $entryPoint) {
        throw 'This profile has UnixPS state from a different checkout.'
    }
    $block = [Convert]::FromBase64String($state.Block)
    # An empty byte pattern matches every file; it cannot establish ownership.
    if (-not $block.Length) {
        throw 'Invalid empty installation block.'
    }
    if (-not (Test-Path -LiteralPath $target) -or (Find-UnixPSBytes ([IO.File]::ReadAllBytes($target)) $block) -lt 0) {
        throw 'UnixPS profile block was modified; resolve it manually before reinstalling.'
    }
    return
}
$existed = Test-Path -LiteralPath $target
[byte[]]$original = @()
if ($existed) {
    $original = [IO.File]::ReadAllBytes($target)
}
$encoding = Get-UnixPSProfileEncoding $original
if ($encoding.GetString($original).Contains('# BEGIN UnixPS')) {
    throw 'An unmanaged UnixPS block exists; inspect it before installation.'
}
$manifest = Join-Path $PSScriptRoot 'UnixPS.psd1'
$null = Test-ModuleManifest -Path $manifest
$escaped = $entryPoint.Replace("'", "''")
$line = if ($ActivationScript) {
    "& '$escaped'"
} else {
    "Import-Module '$escaped' -NoClobber -DisableNameChecking"
}
$text = "`r`n# BEGIN UnixPS`r`n$line`r`n# END UnixPS`r`n"
$block = $encoding.GetBytes($text)
if ($PSCmdlet.ShouldProcess($target, 'Append current-user UnixPS module import')) {
    $parent = [IO.Path]::GetDirectoryName($target)
    $null = [IO.Directory]::CreateDirectory($parent)
    $state = @{
        Version = 1
        Module = $entryPoint
        Block = [Convert]::ToBase64String($block)
        Existed = $existed
    } | ConvertTo-Json
    [IO.File]::WriteAllText($statePath, $state, [Text.UTF8Encoding]::new($false))
    try {
        Write-UnixPSProfileBytes $target ([byte[]]($original+$block))
    }
    catch {
        Remove-Item -LiteralPath $statePath
        throw
    }
}
