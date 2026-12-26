# SPDX-License-Identifier: GPL-3.0-or-later
function watch {
    $tokens = $args
    $pipelineUsed = $MyInvocation.PipelineLength -gt 1
    Invoke-UnixPSCommand 'watch' -Invocation $MyInvocation -Body {
        # Stop at command operand so child options belong to the child.
        $p = Read-UnixPSArguments $tokens @{
            help = 'help'
            n = 'interval:'
            interval = 'interval:'
            exec = 'exec'
            x = 'exec'
            count = 'count:'
            t = 'no-title'
            'no-title' = 'no-title'
        } -StopAtOperand
        if ($p.Options['help']) {
            Write-UnixPSHelp 'watch' 'Periodically invoke a command with literal PowerShell arguments.' '[-n SECONDS] [--count N] [--] COMMAND [ARG ...]' "    -n, --interval N   Delay after each run, default 2 seconds`n    -x, --exec         Direct invocation (always used)`n    -t, --no-title     Hide title`n    --count N          Finite snapshots, required without a terminal`n    COMMAND may also be a PowerShell script block"
            return
        }
        if (-not $p.Operands.Count) {
            throw 'a command or script block is required'
        }
        [double]$interval = 2.0
        if ($p.Options['interval']) {
            if (-not [double]::TryParse([string]$p.Options['interval'], [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$interval)) {
                throw 'interval must be a number'
            }
        }
        if ([double]::IsNaN($interval) -or [double]::IsInfinity($interval) -or $interval -lt 0.1 -or $interval -gt 86400) {
            throw "interval must be between 0.1 and 86400 seconds (received $interval)"
        }
        $count = 0
        if ($p.Options['count']) {
            if (-not [int]::TryParse($p.Options['count'], [ref]$count) -or $count -lt 1) {
                throw 'count must be a positive integer'
            }
        }
        $interactive = -not $pipelineUsed -and -not [Console]::IsOutputRedirected -and -not [Console]::IsInputRedirected -and $env:TERM -ne 'dumb' -and $Host.Name -eq 'ConsoleHost'
        if (-not $interactive -and -not $count) {
            throw 'noninteractive use requires --count N'
        }
        $command = $p.Operands[0]
        $child = @()
        if ($p.Operands.Count -gt 1) {
            $child = @($p.Operands[1..($p.Operands.Count-1)])
        }
        $esc = [char]27
        $iteration = 0
        $cursorWasVisible = $true
        if ($interactive) {
            try {
                $cursorWasVisible = [Console]::CursorVisible
            } catch {

            }
        }
        $native = $null
        $activeNative = $null
        if ($interactive -and $command -isnot [scriptblock]) {
            $resolved = Get-Command -Name $command -ErrorAction Stop
            if ($resolved.CommandType -eq 'Alias') {
                $resolved = $resolved.ResolvedCommand
            }
            if ($resolved.CommandType -eq 'Application' -and [IO.Path]::GetExtension($resolved.Source) -ieq '.exe') {
                $native = $resolved.Source
            }
        }
        $frame = @{
            Width = -1
            Height = -1
            Text = $null
        }
        $output = ''
        $controlCWasInput = $null
        try {
            if ($native) {
                $controlCWasInput = [Console]::TreatControlCAsInput
                [Console]::TreatControlCAsInput = $true
            }
            if ($interactive) {
                [Console]::Write("$esc[?1049h$esc[?25l")
            }
            do {
                $iteration++
                $title = if ($p.Options['no-title']) {
                    ''
                } else {
                    "Every ${interval}s: $command   $(Get-Date -Format T)"
                }
                if ($native) {
                    $activeNative = New-UnixPSWatchProcess $native $child
                    while (-not $activeNative.IsCompleted) {
                        Write-UnixPSWatchFrame $frame $output $title
                        if (Test-UnixPSWatchQuit) {
                            return
                        }
                        Start-Sleep -Milliseconds 50
                    }
                    $global:LASTEXITCODE = $activeNative.ExitCode
                    $output = $activeNative.Finish()
                    $activeNative.Dispose()
                    $activeNative = $null
                } else {
                    $output = (& $command @child 2>&1 | Out-String -Width (Get-UnixPSWidth))
                }
                $output = $output -replace '\x1b\[[0-?]*[ -/]*[@-~]', ''
                if ($interactive) {
                    Write-UnixPSWatchFrame $frame $output $title -Force
                    if (Test-UnixPSWatchQuit) {
                        break
                    }
                } else {
                    $output.TrimEnd()
                }
                if ($count -and $iteration -ge $count) {
                    break
                }
                if ($interactive) {
                    $deadline = [DateTime]::UtcNow.AddSeconds($interval)
                    while ([DateTime]::UtcNow -lt $deadline) {
                        if (Test-UnixPSWatchQuit) {
                            return
                        }
                        Write-UnixPSWatchFrame $frame $output $title
                        Start-Sleep -Milliseconds 50
                    }
                } else {
                    Start-Sleep -Milliseconds ([int]($interval*1000))
                }
            } while ($true)
        } finally {
            if ($activeNative) {
                $activeNative.Dispose()
            }
            if ($null -ne $controlCWasInput) {
                [Console]::TreatControlCAsInput = $controlCWasInput
            }
            if ($interactive) {
                $cursor = if ($cursorWasVisible) {
                    "$esc[?25h"
                } else {
                    "$esc[?25l"
                }
                [Console]::Write("$cursor$esc[?1049l")
            }
        }
    }
}
