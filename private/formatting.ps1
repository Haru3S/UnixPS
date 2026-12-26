function ConvertTo-UnixPSBytes([double]$Bytes) {
    $units = @('B','KiB','MiB','GiB','TiB','PiB'); $index = 0
    while ([Math]::Abs($Bytes) -ge 1024 -and $index -lt $units.Count-1) { $Bytes /= 1024; $index++ }
    '{0:0.0} {1}' -f $Bytes,$units[$index]
}
function Format-UnixPSPercent([double]$Used, [double]$Total) {
    if ($Total -le 0) { return 'n/a' }; '{0:0.0}%' -f (100*$Used/$Total)
}
function Format-UnixPSBar([double]$Used, [double]$Total, [int]$Width = 20) {
    $ratio = if ($Total -gt 0) { [Math]::Min(1.0,[Math]::Max(0.0,$Used/$Total)) } else { 0.0 }
    $filled = [int][Math]::Round($Width*$ratio)
    if ($script:Config.Appearance.Unicode) { $on=[char]0x2588; $off=[char]0x2591 } else { $on='#'; $off='-' }
    (([string]$on)*$filled) + (([string]$off)*($Width-$filled))
}
function Format-UnixPSTreeName($Name, [bool]$Last) {
    if ($script:Config.Appearance.Unicode) {
        $branch = if ($Last) { [char]0x2514 } else { [char]0x251c }
        return "$branch$([char]0x2500)$Name"
    }
    $prefix = if ($Last) { '`-' } else { '|-' }; "$prefix$Name"
}
function Write-UnixPSData {
    param([object[]]$Rows, [string[]]$Columns, [hashtable]$Options, [string[]]$Numeric = @(), [switch]$KeyValue)
    if ($Options.ContainsKey('json')) { ConvertTo-Json -InputObject @($Rows) -Depth 12; return }
    if ($KeyValue) {
        foreach ($row in $Rows) { foreach ($p in $row.PSObject.Properties) { '{0,-24} {1}' -f ($p.Name+':'),(Format-UnixPSStyle $p.Value 'Neutral' $Options) } }; return
    }
    if (-not $Rows.Count) { return }
    $terminalWidth=Get-UnixPSWidth
    if (($Columns.Count*8+2*($Columns.Count-1)) -gt $terminalWidth) {
        foreach ($row in $Rows) {
            foreach ($col in $Columns) {
                $line=('{0}: {1}' -f $col,$row.$col) -replace '[\x00-\x1f\x7f]', '?'
                if ($line.Length -gt $terminalWidth) { $line=$line.Substring(0,$terminalWidth-1)+'~' }
                Format-UnixPSStyle $line 'Neutral' $Options
            }
            ''
        }
        return
    }
    $widths = @{}
    foreach ($col in $Columns) {
        $max = $col.Length
        foreach ($row in $Rows) { $max = [Math]::Max($max, ([string]$row.$col).Length) }
        $widths[$col] = [Math]::Min($max, [Math]::Max(8,[int]((Get-UnixPSWidth)/$Columns.Count)-2))
    }
    foreach ($row in @($null) + $Rows) {
        $cells = foreach ($col in $Columns) {
            $value = if ($null -eq $row) { $col.ToUpperInvariant() } else { [string]$row.$col }
            $value = $value -replace '[\x00-\x1f\x7f]', '?'
            if ($value.Length -gt $widths[$col]) { $value = $value.Substring(0,$widths[$col]-1)+'~' }
            $value = if ($col -in $Numeric) { $value.PadLeft($widths[$col]) } else { $value.PadRight($widths[$col]) }
            $role = if ($null -eq $row) { 'Secondary' } elseif ($col -in $Numeric) { 'Numeric' } else { 'Primary' }
            Format-UnixPSStyle $value $role $Options
        }
        $cells -join '  '
    }
}
