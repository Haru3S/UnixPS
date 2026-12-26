# SPDX-License-Identifier: GPL-3.0-or-later
function Read-UnixPSConfiguration {
    $configurationClock = [Diagnostics.Stopwatch]::StartNew()
    $path = if ($script:ConfigurationPath) {
        [IO.Path]::GetFullPath($script:ConfigurationPath)
    } else {
        Join-Path $script:UnixPSRoot 'config.psd1'
    }
    $c = Import-PowerShellDataFile $path
    if ($c.Appearance -isnot [hashtable] -or $c.Compatibility -isnot [hashtable]) {
        throw 'UnixPS: Appearance and Compatibility must be tables.'
    }
    foreach ($key in @('Icons', 'Unicode', 'Verbose')) {
        if ($c.Appearance[$key] -isnot [bool]) {
            throw "UnixPS: Appearance.$key must be boolean."
        }
    }
    foreach ($key in @('StrictArguments', 'RespectNoColor')) {
        if ($c.Compatibility[$key] -isnot [bool]) {
            throw "UnixPS: Compatibility.$key must be boolean."
        }
    }
    if (-not $c.Compatibility.ContainsKey('CommandMode')) {
        $c.Compatibility.CommandMode = 'Native'
    }
    if ($c.Compatibility.CommandMode -notin @('Unix', 'Native')) {
        throw 'UnixPS: CommandMode must be Unix or Native.'
    }
    if (-not $c.Compatibility.StrictArguments) {
        throw 'UnixPS: StrictArguments must remain true; permissive parsing is unsupported.'
    }
    if ($c.Appearance.Icons) {
        throw 'UnixPS: icons are unsupported; set Icons to false.'
    }
    if ($c.Appearance.Color -notin @('Auto', 'Always', 'Never')) {
        throw 'UnixPS: Color must be Auto, Always, or Never.'
    }
    if ($script:RecordStartup) {
        $script:StartupTimings.ConfigurationDataAndValidationMs = $configurationClock.Elapsed.TotalMilliseconds
    }
    $configurationClock.Restart()
    $script:ThemeInfo = Read-UnixPSTheme $c.Appearance.Theme
    if ($script:RecordStartup) {
        $script:StartupTimings.ThemeResolutionMs = $configurationClock.Elapsed.TotalMilliseconds
    }
    $script:Theme = $script:ThemeInfo.Styles
    $c
}
