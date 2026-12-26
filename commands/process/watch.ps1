# SPDX-License-Identifier: GPL-3.0-or-later
function watch {
    $tokens=$args
    $pipelineUsed=$MyInvocation.PipelineLength -gt 1
    Invoke-UnixPSCommand 'watch' -Invocation $MyInvocation -Body {
        # Stop at command operand so child options belong to the child.
        $p=Read-UnixPSArguments $tokens @{ help='help'; n='interval:'; interval='interval:'; exec='exec'; x='exec'; count='count:'; t='no-title'; 'no-title'='no-title' } -StopAtOperand
        if ($p.Options['help']) { Write-UnixPSHelp 'watch' 'Periodically invoke a command with literal PowerShell arguments.' '[-n SECONDS] [--count N] [--] COMMAND [ARG ...]' "    -n, --interval N   Delay after each run, default 2 seconds`n    -x, --exec         Direct invocation (always used)`n    -t, --no-title     Hide title`n    --count N          Finite snapshots, required without a terminal`n    COMMAND may also be a PowerShell script block"; return }
        if (-not $p.Operands.Count) { throw 'a command or script block is required' }
        [double]$interval=2.0
        if ($p.Options['interval']) { if (-not [double]::TryParse([string]$p.Options['interval'],[Globalization.NumberStyles]::Float,[Globalization.CultureInfo]::InvariantCulture,[ref]$interval)) { throw 'interval must be a number' } }
        if ([double]::IsNaN($interval) -or [double]::IsInfinity($interval) -or $interval -lt 0.1 -or $interval -gt 86400) { throw "interval must be between 0.1 and 86400 seconds (received $interval)" }
        $count=0
        if ($p.Options['count']) { if (-not [int]::TryParse($p.Options['count'],[ref]$count) -or $count -lt 1) { throw 'count must be a positive integer' } }
        $interactive=-not $pipelineUsed -and -not [Console]::IsOutputRedirected -and -not [Console]::IsInputRedirected -and $env:TERM -ne 'dumb' -and $Host.Name -eq 'ConsoleHost'
        if (-not $interactive -and -not $count) { throw 'noninteractive use requires --count N' }
        $command=$p.Operands[0]; $child=@(); if ($p.Operands.Count -gt 1) { $child=@($p.Operands[1..($p.Operands.Count-1)]) }
        $esc=[char]27; $iteration=0
        $cursorWasVisible=$true
        if ($interactive) { try { $cursorWasVisible=[Console]::CursorVisible } catch { } }
        try {
            if ($interactive) { [Console]::Write("$esc[?1049h$esc[?25l") }
            do {
                $iteration++
                $output=(& $command @child 2>&1 | Out-String -Width (Get-UnixPSWidth)) -replace '\x1b\[[0-?]*[ -/]*[@-~]',''
                if ($interactive) {
                    $height=[Math]::Max(1,[Console]::WindowHeight-2)
                    [Console]::Write("$esc[H$esc[2J")
                    if (-not $p.Options['no-title']) { [Console]::WriteLine("Every ${interval}s: $command   $(Get-Date -Format T)") }
                    $lines=@($output -split '\r?\n' | Select-Object -First $height)
                    foreach($line in $lines) { [Console]::WriteLine($line.Substring(0,[Math]::Min($line.Length,[Math]::Max(1,(Get-UnixPSWidth)-1)))) }
                    if ([Console]::KeyAvailable -and [Console]::ReadKey($true).Key -eq 'Q') { break }
                } else { $output.TrimEnd() }
                if ($count -and $iteration -ge $count) { break }
                Start-Sleep -Milliseconds ([int]($interval*1000))
            } while ($true)
        } finally {
            if ($interactive) {
                $cursor=if ($cursorWasVisible) { "$esc[?25h" } else { "$esc[?25l" }
                [Console]::Write("$cursor$esc[?1049l")
            }
        }
    }
}
