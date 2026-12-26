# SPDX-License-Identifier: GPL-3.0-or-later
param([ValidateSet('Color', 'Watch', 'Cancel')][string]$Mode = 'Color')
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/../UnixPS.psd1" -NoClobber -DisableNameChecking -ArgumentList Native
if (-not (& (Get-Module UnixPS) {
    Test-UnixPSTerminal
})) {
    throw 'This check requires a real ANSI terminal with unredirected stdout.'
}
if ($Mode -eq 'Color') {
    if ($null -ne [Environment]::GetEnvironmentVariable('NO_COLOR')) {
        throw 'Run this color check in a child process with NO_COLOR absent; its suppression is tested separately below.'
    }
    & (Get-Module UnixPS) {
        $script:ColorObservations = [System.Collections.Generic.List[bool]]::new()
        $script:OriginalColor = (Get-Item Function:Test-UnixPSColor).ScriptBlock
        function script:Test-UnixPSColor($Options) {
            $enabled = & $script:OriginalColor $Options
            $script:ColorObservations.Add([bool]$enabled)
            $enabled
        }
    }
    'AUTO COLOR BEGIN'
    UnixPS\free -h --verbose
    if (-not (& (Get-Module UnixPS) {
        $script:ColorObservations.Contains($true)
    })) {
        throw 'Direct terminal invocation did not enable automatic color.'
    }
    'AUTO COLOR END'
    $capture = UnixPS\free -h
    if (($capture -join '').Contains([string][char]27)) {
        throw 'Assignment captured automatic ANSI.'
    }
    $pipe = UnixPS\free -h | ForEach-Object {
        $_
    }
    if (($pipe -join '').Contains([string][char]27)) {
        throw 'Pipeline captured automatic ANSI.'
    }
    function Get-TerminalFixture {
        UnixPS\free -h
    }
    $wrapped = Get-TerminalFixture
    if (($wrapped -join '').Contains([string][char]27)) {
        throw 'Captured caller function emitted automatic ANSI.'
    }
    $block = & {
        UnixPS\free -h
    } | ForEach-Object {
        $_
    }
    if (($block -join '').Contains([string][char]27)) {
        throw 'Piped script block emitted automatic ANSI.'
    }
    $forced = UnixPS\free -h --color=always
    if (-not ($forced -join '').Contains([string][char]27)) {
        throw 'Explicit color was not retained in capture.'
    }
    $plain = UnixPS\free -h --plain --color=always
    if (($plain -join '').Contains([string][char]27)) {
        throw 'Plain output contained ANSI.'
    }
    $json = UnixPS\free --json --color=always
    if ($json.Contains([string][char]27)) {
        throw 'JSON contained ANSI.'
    }
    $null = $json | ConvertFrom-Json
    & (Get-Module UnixPS) {
        $script:ColorObservations.Clear()
    }
    try {
        [Environment]::SetEnvironmentVariable('NO_COLOR', '1', 'Process')
        UnixPS\free -h
        if (& (Get-Module UnixPS) {
            $script:ColorObservations.Contains($true)
        }) {
            throw 'NO_COLOR did not suppress default ANSI.'
        }
    } finally {
        [Environment]::SetEnvironmentVariable('NO_COLOR', $null, 'Process')
    }
    $path = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
    try {
        UnixPS\free -h > $path
        if ([IO.File]::ReadAllText($path).Contains([string][char]27)) {
            throw 'Redirection contained automatic ANSI.'
        }
    } finally {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path
        }
    }
    'PASS: terminal auto / captured auto / forced / plain / JSON / redirect'
} else {
    $before = [Console]::CursorVisible
    try {
        if ($Mode -eq 'Watch') {
            UnixPS\watch -n 0.2 --count 3 {
                Get-Date -Format T
            }
        }
        else {
            UnixPS\watch -n 0.2 {
                Get-Date -Format T
            }
        }
    } finally {
        "WATCH RESTORED: cursor=$([Console]::CursorVisible) before=$before"
    }
}
