# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module "$root/UnixPS.psd1" -NoClobber -DisableNameChecking -ArgumentList Native
$module = Get-Module UnixPS
Add-Type -Path "$PSScriptRoot/terminal-harness.cs"
$fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $fixture
$terminal = $null
$savedTerm = $env:TERM
$savedNoColor = [Environment]::GetEnvironmentVariable('NO_COLOR')
try {
    $env:TERM = 'xterm-256color'
    Remove-Item Env:NO_COLOR -ErrorAction SilentlyContinue
    $probe = Join-Path $fixture 'probe.exe'
    $source = Join-Path $fixture 'probe.cs'
    [IO.File]::WriteAllText($source, @'
using System; using System.IO; using System.Diagnostics; using System.Threading;
class Probe { static void Main(string[] args) {
 if(!File.Exists(args[0])) { File.WriteAllText(args[0],"first"); Console.WriteLine("ABCDEFGHIJKLMNOPQRSTUVWXYZ"); return; }
 // Publish only after close; existence alone must never expose a half-written PID.
 File.WriteAllText(args[1]+".tmp",Process.GetCurrentProcess().Id.ToString());
 File.Move(args[1]+".tmp",args[1]); Thread.Sleep(30000);
} }
'@)
    & $module {
        param($source, $probe) Invoke-UnixPSCSharpCompiler (Get-UnixPSCSharpCompiler) @($source) $probe
    } $source $probe
    $bootstrap = Join-Path $fixture 'terminal-bootstrap.exe'
    & $module {
        param($source, $probe) Invoke-UnixPSCSharpCompiler (Get-UnixPSCSharpCompiler) @($source) $probe
    } (Join-Path $PSScriptRoot 'terminal-bootstrap.cs') $bootstrap
    $child = Join-Path $fixture 'child.ps1'
    [IO.File]::WriteAllText($child, @'
param($Root,$Probe,$Counter,$PidFile,$Mode)
$ErrorActionPreference='Stop'
Import-Module "$Root/UnixPS.psd1" -NoClobber -DisableNameChecking -ArgumentList Native
$initialInputMode=[Console]::TreatControlCAsInput
try {
    if ($Mode -eq 'Error') { UnixPS\watch -t $Probe ([string][char]0) }
    else { UnixPS\watch -t -n 0.1 $Probe $Counter $PidFile }
}
finally {
    if ([Console]::TreatControlCAsInput -eq $initialInputMode) { [Console]::WriteLine('WATCH_INPUT_MODE_RESTORED') }
    [Console]::WriteLine('WATCH_FINALLY_REACHED')
}
'@)
    foreach ($cancel in @('Q', 'CtrlC', 'Error')) {
        $counter = Join-Path $fixture "$cancel.counter"
        $pidFile = Join-Path $fixture "$cancel.pid"
        $arguments = '"'+(Get-Process -Id $PID).Path+'" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "'+$child+'" "'+$root+'" "'+$probe+'" "'+$counter+'" "'+$pidFile+'" '+$cancel
        $terminal = [UnixPSTest.TerminalHarness]::new($bootstrap, $arguments, $root)
        $deadline = [DateTime]::UtcNow.AddSeconds(20)
        if ($cancel -eq 'Error') {
            while (-not $terminal.HasExited) {
                if ([DateTime]::UtcNow -gt $deadline) {
                    throw 'Error fixture failed to exit.'
                }
                Start-Sleep -Milliseconds 50
            }
            $deadline = [DateTime]::UtcNow.AddSeconds(2)
            while (-not $terminal.Output.Contains('WATCH_FINALLY_REACHED') -and [DateTime]::UtcNow -lt $deadline) {
                Start-Sleep -Milliseconds 20
            }
            $output = $terminal.Output
            if (-not $output.Contains('NUL') -or -not $output.Contains('WATCH_INPUT_MODE_RESTORED') -or $output -notmatch '\x1b\[\?1049l' -or $output -notmatch '\x1b\[\?25[hl]') {
                throw "A native snapshot error lost terminal restoration: $output"
            }
            'PASS: a native snapshot constructor error restores terminal and input state'
            $terminal.Dispose()
            $terminal = $null
            continue
        }
        while (-not (Test-Path $pidFile)) {
            if ($terminal.HasExited -or [DateTime]::UtcNow -gt $deadline) {
                throw "Watch child did not reach its long-running snapshot: $($terminal.Output)"
            }
            Start-Sleep -Milliseconds 50
        }
        $childId = [int][IO.File]::ReadAllText($pidFile)
        if ($cancel -eq 'Q') {
            $offset = $terminal.Output.Length
            $terminal.Resize(8, 3)
            $deadline = [DateTime]::UtcNow.AddSeconds(5)
            while ($terminal.Output.Substring($offset) -notmatch 'ABCDEFG') {
                if ([DateTime]::UtcNow -gt $deadline) {
                    throw "Narrow terminal frame did not repaint: $($terminal.Output)"
                }
                Start-Sleep -Milliseconds 50
            }
            $offset = $terminal.Output.Length
            $terminal.Resize(40, 10)
            $deadline = [DateTime]::UtcNow.AddSeconds(5)
            while ($terminal.Output.Substring($offset) -notmatch 'ABCDEFGHIJKLMNOPQRSTUVWXYZ') {
                if ([DateTime]::UtcNow -gt $deadline) {
                    throw "Wide terminal frame did not restore full snapshot: $($terminal.Output)"
                }
                Start-Sleep -Milliseconds 50
            }
            'PASS: actual ConPTY shrink/grow repaints cached full snapshot during a long native child'
        }
        $timer = [Diagnostics.Stopwatch]::StartNew()
        if ($cancel -eq 'Q') {
            $terminal.Send('q')
        } else {
            $terminal.Send([string][char]3)
        }
        while (-not $terminal.HasExited) {
            if ($timer.Elapsed.TotalSeconds -gt 5) {
                throw "$cancel did not cancel a long native snapshot: $($terminal.Output)"
            }
            Start-Sleep -Milliseconds 50
        }
        $deadline = [DateTime]::UtcNow.AddSeconds(2)
        while (-not $terminal.Output.Contains('WATCH_FINALLY_REACHED') -and [DateTime]::UtcNow -lt $deadline) {
            Start-Sleep -Milliseconds 20
        }
        $output = $terminal.Output
        if (-not $output.Contains('WATCH_FINALLY_REACHED') -or -not $output.Contains('WATCH_INPUT_MODE_RESTORED') -or $output -notmatch '\x1b\[\?1049l' -or $output -notmatch '\x1b\[\?25[hl]') {
            throw "$cancel lost terminal restoration: $output"
        }
        $running = Get-Process -Id $childId -ErrorAction SilentlyContinue
        if ($running) {
            $null = $running.WaitForExit(2000)
        }
        if (Get-Process -Id $childId -ErrorAction SilentlyContinue) {
            throw "$cancel left an owned native process running."
        }
        "PASS: actual terminal $cancel cancels the owned native child within five seconds and restores terminal state"
        $terminal.Dispose()
        $terminal = $null
    }
} finally {
    if ($terminal) {
        $terminal.Dispose()
    }
    $env:TERM = $savedTerm
    [Environment]::SetEnvironmentVariable('NO_COLOR', $savedNoColor, 'Process')
    Remove-Module UnixPS
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unsafe terminal fixture cleanup'
    }
    for ($attempt = 0;$attempt -lt 10;$attempt++) {
        try {
            Remove-Item -LiteralPath $resolved -Recurse -Force -ErrorAction Stop
            break
        } catch {
            if ($attempt -eq 9) {
                throw
            }
            Start-Sleep -Milliseconds 200
        }
    }
}
'Watch terminal checks completed.'
