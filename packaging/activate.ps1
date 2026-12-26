# SPDX-License-Identifier: GPL-3.0-or-later
# Installed beside state.json; intentionally stable across package upgrades.
$state = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'state.json')) | ConvertFrom-Json
if ($state.PackageId -ne 'UnixPS' -or $state.CurrentVersion -notmatch '^\d+\.\d+\.\d+$') {
    throw 'UnixPS installation state is invalid; use Recover.'
}
$manifest = Join-Path $PSScriptRoot "versions/$($state.CurrentVersion)/UnixPS.psd1"
Import-Module $manifest -Global -NoClobber -DisableNameChecking -ArgumentList @('', (Join-Path $PSScriptRoot 'config.psd1'))
