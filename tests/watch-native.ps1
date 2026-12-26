# SPDX-License-Identifier: GPL-3.0-or-later
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module "$root/UnixPS.psd1" -NoClobber -DisableNameChecking -ArgumentList Native
$module = Get-Module UnixPS
function Assert-Watch($Condition, $Message) {
    if (-not $Condition) {
        throw $Message
    }
    "PASS: $Message"
}
$fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $fixture
$active = $null
$sentinel = $null
try {
    $source = Join-Path $fixture 'probe.cs'
    $probe = Join-Path $fixture 'probe.exe'
    [IO.File]::WriteAllText($source, @'
using System;
using System.Diagnostics;
using System.IO;
using System.Text;
using System.Threading;
class Probe {
 static int Main(string[] args) {
  if(args[0]=="args") { for(int i=1;i<args.Length;i++) Console.WriteLine(Convert.ToBase64String(Encoding.UTF8.GetBytes(args[i]))); return 0; }
  if(args[0]=="status") { Console.Write("out"); Console.Error.Write("err"); return 37; }
  if(args[0]=="text") { byte[] value=Encoding.GetEncoding(int.Parse(args[1])).GetBytes("caf\u00e9"); using(Stream output=Console.OpenStandardOutput()) output.Write(value,0,value.Length); return 0; }
  // Readers use existence as readiness, so publish the completed PID atomically.
  File.WriteAllText(args[1]+".tmp",Process.GetCurrentProcess().Id.ToString());
  File.Move(args[1]+".tmp",args[1]);
  if(args[0]=="spawn") {
   ProcessStartInfo start=new ProcessStartInfo(Process.GetCurrentProcess().MainModule.FileName,"sleep \""+args[2]+"\""); start.UseShellExecute=false; start.CreateNoWindow=true; Process.Start(start);
  }
  Thread.Sleep(30000); return 0;
 }
}
'@, [Text.UTF8Encoding]::new($false))
    & $module {
        param($source, $probe) Invoke-UnixPSCSharpCompiler (Get-UnixPSCSharpCompiler) @($source) $probe
    } $source $probe
    $arguments = @('space value', '', 'quoted"value', 'trailing\', '--colour=never', '*;|&', 'Unicode-'+[char]0x03bb)
    $active = & $module {
        param($probe, $arguments) New-UnixPSWatchProcess $probe (@('args')+$arguments)
    } $probe $arguments
    $deadline = [DateTime]::UtcNow.AddSeconds(10)
    while (-not $active.IsCompleted) {
        if ([DateTime]::UtcNow -gt $deadline) {
            throw 'Native argument fixture timed out.'
        }
        Start-Sleep -Milliseconds 20
    }
    $actual = @($active.Finish().TrimEnd() -split '\r?\n')
    $expected = @($arguments | ForEach-Object {
        [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($_))
    })
    Assert-Watch (($actual -join ',') -ceq ($expected -join ',')) 'owned native watch process preserves literal Windows argv including empty/Unicode/quoted options'
    $active.Dispose()
    $active = $null
    $active = & $module {
        param($probe) New-UnixPSWatchProcess $probe @('status')
    } $probe
    while (-not $active.IsCompleted) {
        Start-Sleep -Milliseconds 20
    }
    Assert-Watch ($active.ExitCode -eq 37 -and $active.Finish() -eq 'outerr') 'watch text snapshots retain native status and merge stderr'
    $active.Dispose()
    $active = $null
    $encoding = [Console]::OutputEncoding
    $active = & $module {
        param($probe, $page) New-UnixPSWatchProcess $probe @('text', [string]$page)
    } $probe $encoding.CodePage
    while (-not $active.IsCompleted) {
        Start-Sleep -Milliseconds 20
    }
    Assert-Watch ($active.Finish() -ceq ('caf'+[char]0x00e9)) 'native watch text honors the host output encoding instead of forcing UTF-8'
    $active.Dispose()
    $active = $null
    $sentinelFile = Join-Path $fixture 'sentinel.pid'
    $parentFile = Join-Path $fixture 'parent.pid'
    $childFile = Join-Path $fixture 'child.pid'
    $start = [Diagnostics.ProcessStartInfo]::new($probe, 'sleep "'+$sentinelFile+'"')
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $sentinel = [Diagnostics.Process]::Start($start)
    $active = & $module {
        param($probe, $parent, $child) New-UnixPSWatchProcess $probe @('spawn', $parent, $child)
    } $probe $parentFile $childFile
    $deadline = [DateTime]::UtcNow.AddSeconds(10)
    while (-not (Test-Path $childFile)) {
        if ([DateTime]::UtcNow -gt $deadline) {
            throw 'Descendant fixture did not start.'
        }
        Start-Sleep -Milliseconds 20
    }
    $parentId = [int][IO.File]::ReadAllText($parentFile)
    $childId = [int][IO.File]::ReadAllText($childFile)
    $active.Dispose()
    $active = $null
    foreach ($processId in @($parentId, $childId)) {
        $running = Get-Process -Id $processId -ErrorAction SilentlyContinue
        if ($running) {
            $null = $running.WaitForExit(2000)
        }
        Assert-Watch (-not (Get-Process -Id $processId -ErrorAction SilentlyContinue)) 'cancellation ends only the owned snapshot process and its descendant'
    }
    Assert-Watch (-not $sentinel.HasExited) 'an independently started unrelated process survives snapshot cancellation'
    & $module {
        $text = "ABCDEFGHIJKLMNOPQRSTUVWXYZ`nsecond line`nthird line"
        $small = Format-UnixPSWatchFrame $text 'title' 8 3
        $large = Format-UnixPSWatchFrame $text 'title' 40 10
        if ($small -notmatch "title`r`nABCDEFG`r`n$" -or $large -notmatch 'ABCDEFGHIJKLMNOPQRSTUVWXYZ') {
            throw 'Resize frame clipping lost complete snapshot data.'
        }
    }
    'PASS: smaller/larger frames re-render complete snapshots with row/column bounds'
} finally {
    if ($active) {
        $active.Dispose()
    }
    if ($sentinel) {
        if (-not $sentinel.HasExited) {
            $sentinel.Kill()
            $sentinel.WaitForExit()
        }
        $sentinel.Dispose()
    }
    Remove-Module UnixPS
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unsafe watch fixture cleanup'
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
'Native watch ownership checks completed.'
