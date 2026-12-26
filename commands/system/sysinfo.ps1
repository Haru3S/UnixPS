# SPDX-License-Identifier: GPL-3.0-or-later
$script:SysInfoLoaded = $false
function sysinfo {
    $tokens = $args
    Invoke-UnixPSCommand 'sysinfo' -Invocation $MyInvocation -Body {
        $spec = Get-UnixPSCommonOptions
        $spec['full'] = 'full'
        $spec['verbose'] = 'full'
        $spec['partitions'] = 'partitions'
        $spec['no-partitions'] = '!partitions'
        $spec['copy'] = 'copy'
        $p = Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) {
            Write-UnixPSHelp 'sysinfo' 'Show concise, shareable hardware specifications.' '[options]' "    --full             Extended specifications (--verbose alias)`n    --partitions       Include verified storage partition information`n    --no-partitions    Hide partitions (default; last flag wins)`n    --copy             Copy selected text/JSON without ANSI`n    --colour=WHEN      Alias for --color=WHEN" -Presentation
            return
        }
        Assert-UnixPSNoOperands $p
        $full = [bool]$p.Options['full']
        $parts = [bool]$p.Options['partitions']
        if (-not $script:SysInfoLoaded) {
            . (Join-Path $script:UnixPSRoot 'private/sysinfo.ps1')
            $script:SysInfoLoaded = $true
        }
        $report = Get-UnixPSSpecReport $full $parts
        if ($p.Options['json']) {
            $text = ConvertTo-Json -InputObject $report -Depth 10
            if ($p.Options['copy']) {
                Set-UnixPSSpecClipboard $text
            }
            $text
            return
        }
        $rows = @(Get-UnixPSSpecLines $report $full $parts)
        $plain = @(foreach ($row in $rows) {
            $label = if ($row.Label) {
                $row.Label+':'
            } else {
                ''
            }
            ($label.PadRight(13)+' '+$row.Text).TrimEnd()
        }) -join [Environment]::NewLine
        if ($p.Options['copy']) {
            Set-UnixPSSpecClipboard $plain
        }
        foreach ($row in $rows) {
            $label = if ($row.Label) {
                $row.Label+':'
            } else {
                ''
            }
            (Format-UnixPSStyle $label.PadRight(13) Secondary $p.Options)+' '+(Format-UnixPSStyle $row.Text Primary $p.Options)
        }
    }
}
