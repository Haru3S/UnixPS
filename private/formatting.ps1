# SPDX-License-Identifier: GPL-3.0-or-later
function ConvertTo-UnixPSBytes([double]$Bytes) {
    $units = @('B', 'KiB', 'MiB', 'GiB', 'TiB', 'PiB')
    $index = 0
    while ([Math]::Abs($Bytes) -ge 1024 -and $index -lt $units.Count-1) {
        $Bytes /= 1024
        $index++
    }
    '{0:0.0} {1}' -f $Bytes, $units[$index]
}
function Format-UnixPSPercent([double]$Used, [double]$Total) {
    if ($Total -le 0) {
        return 'n/a'
    }
    '{0:0.0}%' -f (100*$Used/$Total)
}
function Format-UnixPSBar([double]$Used, [double]$Total, [int]$Width = 20) {
    $ratio = if ($Total -gt 0) {
        [Math]::Min(1.0, [Math]::Max(0.0, $Used/$Total))
    } else {
        0.0
    }
    $filled = [int][Math]::Round($Width*$ratio)
    if ($script:Config.Appearance.Unicode) {
        $on = [char]0x2588
        $off = [char]0x2591
    } else {
        $on = '#'
        $off = '-'
    }
    (([string]$on)*$filled) + (([string]$off)*($Width-$filled))
}
function Format-UnixPSTreeName($Name, [bool]$Last) {
    if ($script:Config.Appearance.Unicode) {
        $branch = if ($Last) {
            [char]0x2514
        } else {
            [char]0x251c
        }
        return "$branch$([char]0x2500)$Name"
    }
    $prefix = if ($Last) {
        '`-'
    } else {
        '|-'
    }
    "$prefix$Name"
}
function Write-UnixPSData {
    param([object[]]$Rows, [string[]]$Columns, [hashtable]$Options, [string[]]$Numeric = @(), [switch]$KeyValue, [hashtable]$Labels = @{

    }, [hashtable]$Roles = @{

    })
    if ($Options.ContainsKey('json')) {
        ConvertTo-Json -InputObject @($Rows) -Depth 12
        return
    }
    if ($KeyValue) {
        foreach ($row in $Rows) {
            $labelWidth = 0
            foreach ($p in $row.PSObject.Properties) {
                $label = if ($Labels.ContainsKey($p.Name)) {
                    $Labels[$p.Name]
                } else {
                    $p.Name
                }
                $labelWidth = [Math]::Max($labelWidth, $label.Length+1)
            }
            foreach ($p in $row.PSObject.Properties) {
                $label = if ($Labels.ContainsKey($p.Name)) {
                    $Labels[$p.Name]
                } else {
                    $p.Name
                }
                $value = if ($null -eq $p.Value) {
                    'unknown'
                } else {
                    [string]$p.Value
                }
                $role = if ($Roles.ContainsKey($p.Name)) {
                    $Roles[$p.Name]
                } elseif ($p.Value -is [ValueType]) {
                    'Numeric'
                } else {
                    'Neutral'
                }
                (Format-UnixPSStyle (($label+':').PadRight($labelWidth)) 'Secondary' $Options)+'  '+(Format-UnixPSStyle $value $role $Options)
            }
        }
        return
    }
    if (-not $Rows.Count) {
        return
    }
    $terminalWidth = Get-UnixPSWidth
    if (($Columns.Count*8+2*($Columns.Count-1)) -gt $terminalWidth) {
        foreach ($row in $Rows) {
            foreach ($col in $Columns) {
                $line = ('{0}: {1}' -f $col, $row.$col) -replace '[\x00-\x1f\x7f]', '?'
                for ($offset = 0;$offset -lt $line.Length;$offset += $terminalWidth) {
                    Format-UnixPSStyle $line.Substring($offset, [Math]::Min($terminalWidth, $line.Length-$offset)) 'Neutral' $Options
                }
            }
            ''
        }
        return
    }
    $widths = @{

    }
    foreach ($col in $Columns) {
        $label = if ($Labels.ContainsKey($col)) {
            $Labels[$col]
        } else {
            $col
        }
        $max = $label.Length
        foreach ($row in $Rows) {
            $max = [Math]::Max($max, ([string]$row.$col).Length)
        }
        $widths[$col] = $max
    }
    # Allocate spare width to the fields that need it rather than capping every
    # column equally. Wrap when the complete row cannot fit; retain every value.
    $available = $terminalWidth-2*($Columns.Count-1)
    while (($widths.Values | Measure-Object -Sum).Sum -gt $available) {
        $largest = $Columns | Sort-Object {
            $widths[$_]
        } -Descending | Select-Object -First 1
        $widths[$largest]--
    }
    foreach ($row in @($null) + $Rows) {
        $values = @{

        }
        $height = 1
        foreach ($col in $Columns) {
            $label = if ($Labels.ContainsKey($col)) {
                $Labels[$col]
            } else {
                $col
            }
            $value = if ($null -eq $row) {
                $label.ToUpperInvariant()
            } else {
                [string]$row.$col
            }
            $value = $value -replace '[\x00-\x1f\x7f]', '?'
            $values[$col] = $value
            $height = [Math]::Max($height, [int][Math]::Ceiling($value.Length/[double]$widths[$col]))
        }
        for ($line = 0;$line -lt $height;$line++) {
            $cells = foreach ($col in $Columns) {
                $offset = $line*$widths[$col]
                $value = if ($offset -lt $values[$col].Length) {
                    $values[$col].Substring($offset, [Math]::Min($widths[$col], $values[$col].Length-$offset))
                } else {
                    ''
                }
                $value = if ($col -in $Numeric) {
                    $value.PadLeft($widths[$col])
                } else {
                    $value.PadRight($widths[$col])
                }
                $role = if ($null -eq $row) {
                    'Secondary'
                } elseif ($Roles.ContainsKey($col)) {
                    $Roles[$col]
                } elseif ($col -in $Numeric) {
                    'Numeric'
                } elseif ($col -eq $Columns[0]) {
                    'Primary'
                } else {
                    'Neutral'
                }
                Format-UnixPSStyle $value $role $Options
            }
            ($cells -join '  ').TrimEnd()
        }
    }
}
