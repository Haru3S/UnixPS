# SPDX-License-Identifier: GPL-3.0-or-later
function free {
    $tokens = $args
    Invoke-UnixPSCommand 'free' -Invocation $MyInvocation -Body {
        $spec = Get-UnixPSCommonOptions
        foreach ($entry in @{
            h = 'human'
            human = 'human'
            b = 'bytes'
            bytes = 'bytes'
            k = 'kibi'
            kibibytes = 'kibi'
            m = 'mebi'
            mebibytes = 'mebi'
            g = 'gibi'
            gibibytes = 'gibi'
        }.GetEnumerator()) {
            $spec[$entry.Key] = $entry.Value
        }
        $p = Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) {
            Write-UnixPSHelp 'free' 'Display Windows physical memory and allocated pagefile usage.' '[options]' "    -h, --human        Human-readable binary units`n    -b, --bytes        Bytes`n    -k, --kibibytes    KiB (default)`n    -m, --mebibytes    MiB`n    -g, --gibibytes    GiB" -Presentation
            return
        }
        Assert-UnixPSNoOperands $p
        $units = @('human', 'bytes', 'kibi', 'mebi', 'gibi' | Where-Object {
            $p.Options[$_]
        })
        if ($units.Count -gt 1) {
            throw 'select one unit option'
        }
        $os = Get-UnixPSCim 'Win32_OperatingSystem'
        $page = @(Get-UnixPSCim 'Win32_PageFileUsage')
        $total = [double]$os.TotalVisibleMemorySize*1024
        $available = [double]$os.FreePhysicalMemory*1024
        $pageTotal = 0.0
        $pageUsed = 0.0
        foreach ($item in $page) {
            $pageTotal += [double]$item.AllocatedBaseSize*1MB
            $pageUsed += [double]$item.CurrentUsage*1MB
        }
        $raw = @([pscustomobject]@{
            Name = 'Mem'
            Total = $total
            Used = $total-$available
            Available = $available
        }, [pscustomobject]@{
            Name = 'Page'
            Total = $pageTotal
            Used = $pageUsed
            Available = $pageTotal-$pageUsed
        })
        if ($p.Options['json']) {
            Write-UnixPSData $raw @() $p.Options
            return
        }
        $divisor = 1024
        if ($p.Options['bytes']) {
            $divisor = 1
        }
        if ($p.Options['mebi']) {
            $divisor = 1MB
        }
        if ($p.Options['gibi']) {
            $divisor = 1GB
        }
        $rows = @(foreach ($r in $raw) {
            $values = @{

            }
            foreach ($key in @('Total', 'Used', 'Available')) {
                $values[$key] = if ($p.Options['human']) {
                    ConvertTo-UnixPSBytes $r.$key
                } else {
                    [string][Math]::Floor($r.$key/$divisor)
                }
            }
            [pscustomobject]@{
                Name = $r.Name
                Total = $values.Total
                Used = $values.Used
                Available = $values.Available
                Usage = Format-UnixPSPercent $r.Used $r.Total
            }
        })
        Write-UnixPSData $rows @('Name', 'Total', 'Used', 'Available', 'Usage') $p.Options @('Total', 'Used', 'Available', 'Usage')
        if ($p.Options['verbose'] -or $script:Config.Appearance.Verbose) {
            foreach ($r in $raw) {
                $role = if ($r.Total -gt 0 -and $r.Used/$r.Total -ge 0.95) {
                    'Error'
                } elseif ($r.Total -gt 0 -and $r.Used/$r.Total -ge 0.8) {
                    'Warning'
                } else {
                    'Success'
                }
                '{0} {1} {2}' -f (Format-UnixPSStyle $r.Name.PadRight(8) 'Secondary' $p.Options), (Format-UnixPSStyle (Format-UnixPSBar $r.Used $r.Total) $role $p.Options), (Format-UnixPSStyle (Format-UnixPSPercent $r.Used $r.Total) 'Numeric' $p.Options)
            }
        }
    }
}
