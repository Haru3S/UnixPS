# SPDX-License-Identifier: GPL-3.0-or-later
# Disposable terminal validation; configuration and terminal settings stay unchanged.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module "$root/UnixPS.psd1" -NoClobber -DisableNameChecking -ArgumentList Native
$module = Get-Module UnixPS
if (-not (& $module {
    Test-UnixPSTerminal
})) {
    throw 'Theme checks require an ANSI terminal with unredirected stdout.'
}
if ($null -ne [Environment]::GetEnvironmentVariable('NO_COLOR')) {
    throw 'Start this disposable test child with NO_COLOR absent.'
}
$fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $fixture
try {
    & $module {
        param($fixture, $root)
        $saved = $script:Theme
        $owner = $script:Config.Appearance.Theme
        $targets = @(Find-UnixPSCoreutils | Where-Object BaseName -eq ls)
        if ($targets.Count -ne 1) {
            throw 'Expected one installed Coreutils ls.'
        }
        try {
            foreach ($name in @('Default', 'Catppuccin Mocha', 'Dracula', 'Nord')) {
                $theme = Read-UnixPSTheme $name
                $script:Theme = $theme.Styles
                "THEME $name BEGIN"
                foreach ($role in @('Primary', 'Success', 'Numeric', 'Warning', 'Error', 'Reference', 'Secondary', 'Neutral')) {
                    Format-UnixPSStyle $role $role @{
                        color = 'always'
                    }
                }
                $launcher = New-UnixPSNativeColorLauncher ls $targets[0].FullName (Join-Path $fixture ($name.Replace(' ', '-')))
                & $launcher -ld (Join-Path $root 'commands')
                if ($LASTEXITCODE) {
                    throw "Native ls failed for $name."
                }
                $captured = & $launcher -ld (Join-Path $root 'commands')
                if (($captured -join '').Contains([string][char]27)) {
                    throw "Native capture contains automatic ANSI for $name."
                }
                $forced = & $launcher --color=always -d (Join-Path $root 'commands')
                if (-not ($forced -join '').Contains("$([char]27)[$($theme.Styles.Primary)m")) {
                    throw "Native forced palette mismatch for $name (unset inherited LS_COLORS for this test)."
                }
                "THEME $name END: native auto, forced palette, and clean capture passed"
            }
            if ($script:Config.Appearance.Theme -ne $owner) {
                throw 'Owner theme configuration changed.'
            }
        } finally {
            $script:Theme = $saved
        }
    } $fixture $root
    'Theme terminal checks completed.'
} finally {
    Remove-Module UnixPS
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unsafe fixture cleanup'
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
