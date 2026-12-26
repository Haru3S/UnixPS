# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding(SupportsShouldProcess)]
param([string]$ProfilePath = $PROFILE.CurrentUserCurrentHost)
$ErrorActionPreference='Stop'
. (Join-Path $PSScriptRoot 'private/profile.ps1')
$target=Resolve-UnixPSProfilePath $ProfilePath
$statePath=$target+'.unixps.json'
if (Test-Path -LiteralPath $statePath) {
    if ((Get-Item -LiteralPath $statePath -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw 'Linked installation state is unsupported.' }
    $state=Get-Content -LiteralPath $statePath -Raw | ConvertFrom-Json
    if ($state.Module -ne (Join-Path $PSScriptRoot 'UnixPS.psd1')) { throw 'This profile has UnixPS state from a different checkout.' }
    $block=[Convert]::FromBase64String($state.Block)
    if (-not (Test-Path -LiteralPath $target) -or (Find-UnixPSBytes ([IO.File]::ReadAllBytes($target)) $block) -lt 0) { throw 'UnixPS profile block was modified; resolve it manually before reinstalling.' }
    return
}
$existed=Test-Path -LiteralPath $target
[byte[]]$original=@(); if($existed) { $original=[IO.File]::ReadAllBytes($target) }
$encoding=Get-UnixPSProfileEncoding $original
if ($encoding.GetString($original).Contains('# BEGIN UnixPS')) { throw 'An unmanaged UnixPS block exists; inspect it before installation.' }
$manifest=Join-Path $PSScriptRoot 'UnixPS.psd1'
$null=Test-ModuleManifest -Path $manifest
$escaped=$manifest.Replace("'","''")
$text="`r`n# BEGIN UnixPS`r`nImport-Module '$escaped' -NoClobber -DisableNameChecking`r`n# END UnixPS`r`n"
$block=$encoding.GetBytes($text)
if ($PSCmdlet.ShouldProcess($target,'Append current-user UnixPS module import')) {
    $parent=[IO.Path]::GetDirectoryName($target)
    $null=[IO.Directory]::CreateDirectory($parent)
    $state=@{ Version=1; Module=$manifest; Block=[Convert]::ToBase64String($block); Existed=$existed } | ConvertTo-Json
    [IO.File]::WriteAllText($statePath,$state,[Text.UTF8Encoding]::new($false))
    try { Write-UnixPSProfileBytes $target ([byte[]]($original+$block)) }
    catch { Remove-Item -LiteralPath $statePath; throw }
}
