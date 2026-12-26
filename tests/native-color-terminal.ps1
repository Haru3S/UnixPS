# SPDX-License-Identifier: GPL-3.0-or-later
# Run in a disposable ANSI terminal process with NO_COLOR absent initially.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module "$root/UnixPS.psd1" -NoClobber -DisableNameChecking
if (-not (& (Get-Module UnixPS) {
    Test-UnixPSTerminal
})) {
    throw 'Native color terminal checks require an ANSI terminal with unredirected stdout.'
}
if ($null -ne [Environment]::GetEnvironmentVariable('NO_COLOR')) {
    throw 'Start this test child with NO_COLOR absent; suppression is tested explicitly below.'
}
function Assert-NativeTerminal($Condition, $Message) {
    if (-not $Condition) {
        throw $Message
    }
    "PASS: $Message"
}
$fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $fixture
try {
    $path = Join-Path $root 'commands'
    $file = Join-Path $fixture 'input.txt'
    [IO.File]::WriteAllText($file, "native-color-hit`n--color=never`n")
    $candidateEnvironment = @{

    }
    foreach ($name in @('LS_COLORS', 'CLICOLOR', 'LS_OPTIONS')) {
        $candidateEnvironment[$name] = [Environment]::GetEnvironmentVariable($name)
    }
    try {
        [Environment]::SetEnvironmentVariable('LS_COLORS', 'di=01;31', 'Process')
        [Environment]::SetEnvironmentVariable('CLICOLOR', '1', 'Process')
        [Environment]::SetEnvironmentVariable('LS_OPTIONS', '--color=auto', 'Process')
        $original = & (Get-Module UnixPS) {
            $script:CompatibilityState.NativeColor.ls.Target
        }
        'UPSTREAM NATIVE ENVIRONMENT PROBE BEGIN'
        & $original -ld $path
        'UPSTREAM NATIVE ENVIRONMENT PROBE END'
    } finally {
        foreach ($name in $candidateEnvironment.Keys) {
            if ($null -eq $candidateEnvironment[$name]) {
                Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue
            }
            else {
                [Environment]::SetEnvironmentVariable($name, $candidateEnvironment[$name], 'Process')
            }
        }
    }
    'NATIVE LS DEFAULT AUTO BEGIN'
    ls -ld $path
    'NATIVE LS DEFAULT AUTO END'
    'NATIVE GREP DEFAULT AUTO BEGIN'
    grep native-color-hit $file
    grep -n -e '--color=never' $file
    'NATIVE GREP DEFAULT AUTO END'
    $alternate = & (Get-Module UnixPS) {
        param($cache)
        $mode = $script:Config.Appearance.Color
        try {
            $script:Config.Appearance.Color = 'Never'
            New-UnixPSNativeColorLauncher ls $script:CompatibilityState.NativeColor.ls.Target $cache
        } finally {
            $script:Config.Appearance.Color = $mode
        }
    } (Join-Path $fixture 'never')
    'NATIVE CONFIGURED NEVER BEGIN'
    & $alternate -ld $path
    'NATIVE CONFIGURED NEVER END'
    foreach ($mode in @('auto', 'always', 'never')) {
        "NATIVE LS EXPLICIT $mode BEGIN"
        ls -ld "--color=$mode" $path
        "NATIVE LS EXPLICIT $mode END"
    }
    $capture = ls -ld $path
    Assert-NativeTerminal (-not ($capture -join '').Contains([string][char]27)) 'captured native ls is ANSI-free'
    $pipe = ls -ld $path | ForEach-Object {
        $_
    }
    Assert-NativeTerminal (-not ($pipe -join '').Contains([string][char]27)) 'piped native ls is ANSI-free'
    $grepCapture = grep native-color-hit $file
    Assert-NativeTerminal (-not ($grepCapture -join '').Contains([string][char]27)) 'captured native grep is ANSI-free'
    $redirect = Join-Path $fixture 'redirect.txt'
    ls -ld $path > $redirect
    Assert-NativeTerminal (-not [IO.File]::ReadAllText($redirect).Contains([string][char]27)) 'redirected native ls is ANSI-free'
    $forced = ls --color=always -d $path
    Assert-NativeTerminal (($forced -join '').Contains([string][char]27)) 'explicit native always retains ANSI in capture'
    $never = ls --color=never -d $path
    Assert-NativeTerminal (-not ($never -join '').Contains([string][char]27)) 'explicit native never disables ANSI'
    [Environment]::SetEnvironmentVariable('NO_COLOR', '1', 'Process')
    'NATIVE NO_COLOR BEGIN'
    ls -ld $path
    grep native-color-hit $file
    'NATIVE NO_COLOR END'
    $forced = ls --color=always -d $path
    Assert-NativeTerminal (($forced -join '').Contains([string][char]27)) 'explicit native always overrides NO_COLOR'
    Remove-Item Env:NO_COLOR -ErrorAction SilentlyContinue
    'Native color terminal checks completed.'
} finally {
    Remove-Module UnixPS
    Remove-Item Env:NO_COLOR -ErrorAction SilentlyContinue
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unsafe fixture cleanup'
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
