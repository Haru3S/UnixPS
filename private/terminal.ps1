function Get-UnixPSWidth {
    try { if ($Host.UI.RawUI.WindowSize.Width -gt 0) { return [Math]::Max(20, $Host.UI.RawUI.WindowSize.Width) } } catch { }
    80
}
function Test-UnixPSColor($Options) {
    if ($Options.ContainsKey('json') -or $Options.ContainsKey('plain')) { return $false }
    $mode = $script:Config.Appearance.Color.ToLowerInvariant()
    if ($Options.ContainsKey('color')) { $mode = $Options.color }
    if ($mode -eq 'never') { return $false }
    if ($mode -eq 'always') { return $true }
    if ($script:Config.Compatibility.RespectNoColor -and $null -ne [Environment]::GetEnvironmentVariable('NO_COLOR')) { return $false }
    # PowerShell pipelines cannot reliably be identified from Console redirection.
    # Auto deliberately remains plain; explicit always is the opt-in for styled strings.
    $false
}
function Format-UnixPSStyle($Text, $Role, $Options) {
    if (-not (Test-UnixPSColor $Options)) { return [string]$Text }
    $hex = $script:Theme[$Role].TrimStart('#')
    $rgb = 0,2,4 | ForEach-Object { [Convert]::ToInt32($hex.Substring($_,2),16) }
    $esc = [char]27
    "$esc[38;2;$($rgb -join ';')m$Text$esc[0m"
}
