function Read-UnixPSConfiguration {
    $c = Import-PowerShellDataFile (Join-Path $script:UnixPSRoot 'config.psd1')
    if ($c.Appearance -isnot [hashtable] -or $c.Compatibility -isnot [hashtable]) { throw 'UnixPS: Appearance and Compatibility must be tables.' }
    foreach ($key in @('Icons', 'Unicode', 'Verbose')) {
        if ($c.Appearance[$key] -isnot [bool]) { throw "UnixPS: Appearance.$key must be boolean." }
    }
    foreach ($key in @('StrictArguments', 'RespectNoColor')) {
        if ($c.Compatibility[$key] -isnot [bool]) { throw "UnixPS: Compatibility.$key must be boolean." }
    }
    if (-not $c.Compatibility.ContainsKey('CommandMode')) { $c.Compatibility.CommandMode = 'Native' }
    if ($c.Compatibility.CommandMode -notin @('Unix', 'Native')) { throw 'UnixPS: CommandMode must be Unix or Native.' }
    if (-not $c.Compatibility.StrictArguments) { throw 'UnixPS: StrictArguments must remain true; permissive parsing is unsupported.' }
    if ($c.Appearance.Icons) { throw 'UnixPS: icons are unsupported; set Icons to false.' }
    if ($c.Appearance.Color -notin @('Auto', 'Always', 'Never')) { throw 'UnixPS: Color must be Auto, Always, or Never.' }
    if ($c.Appearance.Theme -notmatch '^[A-Za-z0-9_-]+$') { throw 'UnixPS: invalid theme name.' }
    $script:Theme = Import-PowerShellDataFile (Join-Path $script:UnixPSRoot "themes/$($c.Appearance.Theme).psd1")
    foreach ($role in @('Primary','Success','Numeric','Warning','Error','Reference','Secondary','Neutral')) {
        if ($script:Theme[$role] -notmatch '^#[0-9A-Fa-f]{6}$') { throw "UnixPS: theme role $role must be #RRGGBB." }
    }
    $c
}
