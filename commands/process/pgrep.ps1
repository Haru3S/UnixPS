# SPDX-License-Identifier: GPL-3.0-or-later
function pgrep {
    $tokens = $args
    Invoke-UnixPSCommand 'pgrep' -Invocation $MyInvocation -Body {
        $spec = Get-UnixPSCommonOptions
        foreach ($entry in @{
            l = 'list-name'
            'list-name' = 'list-name'
            c = 'count'
            count = 'count'
            i = 'ignore-case'
            'ignore-case' = 'ignore-case'
            x = 'exact'
            exact = 'exact'
            v = 'inverse'
            inverse = 'inverse'
            f = 'full'
            full = 'full'
            a = 'list-full'
            'list-full' = 'list-full'
        }.GetEnumerator()) {
            $spec[$entry.Key] = $entry.Value
        }
        $p = Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) {
            Write-UnixPSHelp 'pgrep' 'Match Windows processes with a .NET regular expression; excludes this host.' '[options] PATTERN' "    -l, --list-name    PID and process name`n    -a, --list-full    PID and command line (CIM required)`n    -f, --full         Match command line (CIM required)`n    -i, --ignore-case  Case-insensitive regex`n    -x, --exact        Match entire name or command line`n    -v, --inverse      Invert match`n    -c, --count        Print match count" -Presentation
            return
        }
        if ($p.Operands.Count -ne 1) {
            throw 'exactly one regular expression is required'
        }
        $pattern = [string]$p.Operands[0]
        if ($p.Options['exact']) {
            $pattern = '\A(?:'+$pattern+')\z'
        }
        $flags = [System.Text.RegularExpressions.RegexOptions]::None
        if ($p.Options['ignore-case']) {
            $flags = [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
        }
        $regex = [regex]::new($pattern, $flags, [TimeSpan]::FromSeconds(1))
        if ($p.Options['full'] -or $p.Options['list-full']) {
            $processes = @(Get-UnixPSCim 'Win32_Process' | ForEach-Object {
                [pscustomobject]@{
                    Id = [int]$_.ProcessId
                    Name = ([string]$_.Name -replace '\.exe$', '')
                    CommandLine = $_.CommandLine
                }
            })
        } else {
            $processes = @(Get-Process -ErrorAction Stop | ForEach-Object {
                [pscustomobject]@{
                    Id = $_.Id
                    Name = $_.ProcessName
                    CommandLine = $null
                }
            })
        }
        $rows = @(foreach ($proc in $processes) {
            if ($proc.Id -eq $PID) {
                continue
            }
            $subject = if ($p.Options['full']) {
                $proc.CommandLine
            } else {
                $proc.Name
            }
            # An inaccessible command line cannot be evaluated even for inverse matching.
            if ($null -eq $subject) {
                continue
            }
            $match = $regex.IsMatch([string]$subject)
            if ($p.Options['inverse']) {
                $match = -not $match
            }
            if ($match) {
                $proc
            }
        })
        if (-not $rows.Count) {
            $global:LASTEXITCODE = 1
        }
        if ($p.Options['json']) {
            Write-UnixPSData $rows @() $p.Options
        }
        elseif ($p.Options['count']) {
            $rows.Count
        }
        else {
            foreach ($row in $rows) {
                if ($p.Options['list-full']) {
                    '{0} {1}' -f $row.Id, $row.CommandLine
                }
                elseif ($p.Options['list-name'] -or $p.Options['verbose'] -or $script:Config.Appearance.Verbose) {
                    Format-UnixPSStyle ('{0} {1}' -f $row.Id, $row.Name) 'Numeric' $p.Options
                }
                else {
                    Format-UnixPSStyle $row.Id 'Numeric' $p.Options
                }
            }
        }
    }
}
