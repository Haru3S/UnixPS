# SPDX-License-Identifier: GPL-3.0-or-later
# Native launcher interoperability tests. No live profile or terminal settings change.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
function Assert-ColorNative($Condition, $Message) {
    if (-not $Condition) {
        throw $Message
    }
    "PASS: $Message"
}
function Invoke-ColorNativeProcess($File, $Arguments, [byte[]]$InputBytes = @(), [hashtable]$Environment = @{

}) {
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $File
    $start.Arguments = $Arguments
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    foreach ($key in $Environment.Keys) {
        if ($null -eq $Environment[$key]) {
            $start.EnvironmentVariables.Remove($key)
        }
        else {
            $start.EnvironmentVariables[$key] = [string]$Environment[$key]
        }
    }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    $out = [IO.MemoryStream]::new()
    $err = [IO.MemoryStream]::new()
    try {
        $null = $process.Start()
        $stdout = $process.StandardOutput.BaseStream.CopyToAsync($out)
        $stderr = $process.StandardError.BaseStream.CopyToAsync($err)
        $process.StandardInput.BaseStream.Write($InputBytes, 0, $InputBytes.Length)
        $process.StandardInput.Close()
        if (-not $process.WaitForExit(30000)) {
            $process.Kill()
            throw 'Native test process timed out.'
        }
        $stdout.Wait()
        $stderr.Wait()
        [pscustomobject]@{
            Status = $process.ExitCode
            Out = $out.ToArray()
            Err = $err.ToArray()
            Text = [Text.Encoding]::UTF8.GetString($out.ToArray())
        }
    } finally {
        $process.Dispose()
        $out.Dispose()
        $err.Dispose()
    }
}
Import-Module "$root/UnixPS.psd1" -NoClobber -DisableNameChecking -ArgumentList Native
$module = Get-Module UnixPS
Assert-ColorNative ((Get-Alias ls).Definition -eq 'Get-ChildItem' -and (& $module {
    $script:CompatibilityState.NativeColor.Count
}) -eq 0) 'Native mode installs no color launchers or aliases'
$core = @(& $module {
    Find-UnixPSCoreutils
})
$directory = $core[0].DirectoryName
$lsTarget = Join-Path $directory 'ls.exe'
$grepTarget = Join-Path $directory 'grep.exe'
$fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $fixture
$beforeLsColors = [Environment]::GetEnvironmentVariable('LS_COLORS')
$beforeGrepColors = [Environment]::GetEnvironmentVariable('GREP_COLORS')
try {
    $ls = & $module {
        param($target) New-UnixPSNativeColorLauncher ls $target
    } $lsTarget
    $grep = & $module {
        param($target) New-UnixPSNativeColorLauncher grep $target
    } $grepTarget
    $environment = @{
        TERM = 'xterm-256color'
        NO_COLOR = $null
        LS_COLORS = $null
        GREP_COLORS = $null
    }
    $operand = '"'+(Join-Path $root 'commands')+'"'
    $raw = Invoke-ColorNativeProcess $lsTarget "-ld $operand" @() $environment
    Assert-ColorNative (-not $raw.Text.Contains([string][char]27)) 'native configuration baseline does not enable ls colors'
    $probeEnvironment = @{
        TERM = 'xterm-256color'
        NO_COLOR = $null
        LS_COLORS = 'di=01;31'
        CLICOLOR = '1'
        LS_OPTIONS = '--color=always'
    }
    $probeResult = Invoke-ColorNativeProcess $lsTarget "-ld $operand" @() $probeEnvironment
    Assert-ColorNative (-not $probeResult.Text.Contains([string][char]27)) 'installed ls has no automatic enablement from LS_COLORS/CLICOLOR/LS_OPTIONS configuration'
    $auto = Invoke-ColorNativeProcess $ls "-ld $operand" @() $environment
    Assert-ColorNative (-not $auto.Text.Contains([string][char]27)) 'implicit ls color remains clean when stdout is redirected'
    foreach ($mode in @('auto', 'always', 'never')) {
        $actual = Invoke-ColorNativeProcess $ls "--color=$mode -ld $operand" @() $environment
        $expected = Invoke-ColorNativeProcess $lsTarget "--color=$mode -ld $operand" @() $environment
        # For always the launcher deliberately supplies the selected theme, so compare style policy and text.
        $strip = '\x1b\[[0-?]*[ -/]*[@-~]'
        Assert-ColorNative (($actual.Text -replace $strip, '') -eq ($expected.Text -replace $strip, '') -and $actual.Status -eq $expected.Status) "explicit --color=$mode preserves native output and status"
        Assert-ColorNative ($actual.Text.Contains([string][char]27) -eq ($mode -eq 'always')) "explicit --color=$mode retains its ANSI policy"
    }
    $forced = Invoke-ColorNativeProcess $ls "--color=always -d $operand" @() $environment
    Assert-ColorNative ($forced.Text.Contains('38;2;137;180;250')) 'ls child uses the selected Catppuccin directory color'
    $alternate = & $module {
        param($target, $cache)
        $theme = $script:Theme
        $mode = $script:Config.Appearance.Color
        try {
            $script:Theme = (Read-UnixPSTheme Dracula).Styles
            $script:Config.Appearance.Color = 'Never'
            New-UnixPSNativeColorLauncher ls $target $cache
        } finally {
            $script:Theme = $theme
            $script:Config.Appearance.Color = $mode
        }
    } $lsTarget (Join-Path $fixture 'alternate')
    $forced = Invoke-ColorNativeProcess $alternate "--color=always -d $operand" @() $environment
    Assert-ColorNative ($forced.Text.Contains('38;2;189;147;249')) 'Dracula reaches the child and explicit color overrides configured Never'
    $default = & $module {
        param($target, $cache)
        $theme = $script:Theme
        try {
            $script:Theme = (Read-UnixPSTheme Default).Styles
            New-UnixPSNativeColorLauncher ls $target $cache
        } finally {
            $script:Theme = $theme
        }
    } $lsTarget (Join-Path $fixture 'default')
    $forced = Invoke-ColorNativeProcess $default "--color=always -d $operand" @() $environment
    Assert-ColorNative ($forced.Text -match '\x1b\[34m' -and -not $forced.Text.Contains('38;2')) 'Default native directory color inherits terminal ANSI blue'
    $existing = @{
        TERM = 'xterm-256color'
        NO_COLOR = $null
        LS_COLORS = 'di=01;31'
    }
    $forced = Invoke-ColorNativeProcess $ls "--color=always -d $operand" @() $existing
    Assert-ColorNative ($forced.Text -match '\x1b\[(?:0?1;)?31m') 'existing LS_COLORS overrides the generated palette'
    $noColor = @{
        TERM = 'xterm-256color'
        NO_COLOR = '1'
        LS_COLORS = $null
    }
    $no = Invoke-ColorNativeProcess $ls "-d $operand" @() $noColor
    $yes = Invoke-ColorNativeProcess $ls "--color=always -d $operand" @() $noColor
    Assert-ColorNative (-not $no.Text.Contains([string][char]27) -and $yes.Text.Contains([string][char]27)) 'NO_COLOR suppresses implicit color while explicit always wins'

    # A child fixture checks raw command-line forwarding, large binary streams,
    # stderr separation, and nonzero status without depending on ls/grep output formats.
    $unicode = Join-Path $fixture ('path with spaces '+[char]0x03bb)
    $null = New-Item -ItemType Directory -Path $unicode
    $probeSource = Join-Path $fixture 'probe.cs'
    $probe = Join-Path $unicode 'probe.exe'
    $code = @'
using System;
using System.IO;
using System.Text;
using System.Runtime.InteropServices;
class Probe {
 [DllImport("kernel32.dll", CharSet=CharSet.Unicode)] static extern IntPtr GetCommandLineW();
 static int Main(string[] args) {
  int i=args.Length>0 && args[0].StartsWith("--color=") ? 1 : 0;
  string mode=args[i++];
  if(mode=="copy") { using(Stream output=Console.OpenStandardOutput()) Console.OpenStandardInput().CopyTo(output); return 0; }
  if(mode=="status") { Console.Error.Write("fixture-error"); return 37; }
  if(mode=="raw") { Console.Write(Convert.ToBase64String(Encoding.Unicode.GetBytes(Marshal.PtrToStringUni(GetCommandLineW())))); return 0; }
  for(;i<args.Length;i++) Console.WriteLine(Convert.ToBase64String(Encoding.Unicode.GetBytes(args[i])));
  return 0;
 }
}
'@
    [IO.File]::WriteAllText($probeSource, $code, [Text.UTF8Encoding]::new($false))
    & $module {
        param($source, $output) Invoke-UnixPSCSharpCompiler (Get-UnixPSCSharpCompiler) @($source) $output
    } $probeSource $probe
    $launcher = & $module {
        param($target, $cache) New-UnixPSNativeColorLauncher ls $target $cache
    } $probe (Join-Path $fixture 'cache with spaces')
    $arguments = @('--color=never', 'args', 'space value', '', 'quoted"value', 'tail\', 'two\"quotes', '; $ literal', ('Unicode-'+[char]0x03bb), '*', '--', '--color=always')
    $actual = @(& $launcher @arguments)
    $actualStatus = $LASTEXITCODE
    $expected = @(& $probe @arguments)
    Assert-ColorNative (($actual -join ',') -eq ($expected -join ',') -and $actualStatus -eq $LASTEXITCODE) 'launcher preserves host-native empty/quoted/Unicode/wildcard/metacharacter arguments'
    $rawArguments = @('--color=never', 'raw', 'space value', '', 'quoted"value', 'tail\')
    $actual = & $launcher @rawArguments
    $expected = & $probe @rawArguments
    Assert-ColorNative ($actual -eq $expected) 'original raw child command line is unchanged when color is explicit'
    $nativeArguments = @('args', '--colour=always', '--', '--colour', 'never')
    $actual = @(& $launcher @nativeArguments)
    $expected = @(& $probe @nativeArguments)
    Assert-ColorNative (($actual -join ',') -eq ($expected -join ',')) 'native colour-looking arguments are forwarded without UnixPS spelling normalization'
    $bytes = [byte[]]::new(1048576)
    for ($i = 0;$i -lt $bytes.Length;$i++) {
        $bytes[$i] = [byte]($i%256)
    }
    $copy = Invoke-ColorNativeProcess $launcher 'copy' $bytes $environment
    Assert-ColorNative ($copy.Status -eq 0 -and [Convert]::ToBase64String($copy.Out) -eq [Convert]::ToBase64String($bytes)) 'inherited stdin/stdout preserve 1 MiB of arbitrary bytes without transcoding'
    $status = Invoke-ColorNativeProcess $launcher 'status' @() $environment
    Assert-ColorNative ($status.Status -eq 37 -and [Text.Encoding]::UTF8.GetString($status.Err) -eq 'fixture-error' -and $status.Out.Length -eq 0) 'child stderr and nonzero exit code are preserved separately'
    foreach ($argsText in @('-e "--color=never"', '--regexp "--color=always"', '-n -e "--color=never"')) {
        $data = [Text.Encoding]::UTF8.GetBytes("--color=never`n--color=always`n")
        $actual = Invoke-ColorNativeProcess $grep $argsText $data $environment
        $expected = Invoke-ColorNativeProcess $grepTarget $argsText $data $environment
        Assert-ColorNative ([Convert]::ToBase64String($actual.Out) -eq [Convert]::ToBase64String($expected.Out) -and $actual.Status -eq $expected.Status) "grep option values are not misread as explicit color: $argsText"
    }
    $patternFile = Join-Path $fixture '--color=always'
    [IO.File]::WriteAllText($patternFile, 'fixture')
    $actual = Invoke-ColorNativeProcess $ls ('-- "'+$patternFile+'"') @() $environment
    Assert-ColorNative ($actual.Status -eq 0 -and -not $actual.Text.Contains([string][char]27)) 'argument termination preserves color-looking operands'
    $grepped = Invoke-ColorNativeProcess $grep '--color=always fixture' ([Text.Encoding]::UTF8.GetBytes("fixture`n")) $environment
    Assert-ColorNative ($grepped.Status -eq 0 -and $grepped.Text.Contains([string][char]27)) 'native grep supports explicit color through inherited streams'
    foreach ($case in @(@{
        Launcher = $grep
        Target = $grepTarget
        Args = 'absent-pattern'
    }, @{
        Launcher = $grep
        Target = $grepTarget
        Args = '--unsupported-option'
    }, @{
        Launcher = $ls
        Target = $lsTarget
        Args = '--color=invalid'
    })) {
        $actual = Invoke-ColorNativeProcess $case.Launcher $case.Args ([Text.Encoding]::UTF8.GetBytes("fixture`n")) $environment
        $expected = Invoke-ColorNativeProcess $case.Target $case.Args ([Text.Encoding]::UTF8.GetBytes("fixture`n")) $environment
        Assert-ColorNative ($actual.Status -eq $expected.Status -and [Convert]::ToBase64String($actual.Err) -eq [Convert]::ToBase64String($expected.Err)) "native failure status/stderr retained: $($case.Args)"
    }
    if ($PSVersionTable.PSVersion -ge [version]'7.4') {
        $source = Join-Path $fixture 'binary'
        $dest = Join-Path $fixture 'copy'
        [IO.File]::WriteAllBytes($source, $bytes)
        & (Join-Path $directory 'cat.exe') $source | & $launcher copy > $dest
        Assert-ColorNative ([Convert]::ToBase64String([IO.File]::ReadAllBytes($dest)) -eq [Convert]::ToBase64String($bytes)) 'PowerShell 7 native launcher pipeline/redirection preserves all bytes'
        $grepBytes = [byte[]]((0..255)+10)
        [IO.File]::WriteAllBytes($source, $grepBytes)
        & (Join-Path $directory 'cat.exe') $source | & $grep -aU '^' > $dest
        Assert-ColorNative ([Convert]::ToBase64String([IO.File]::ReadAllBytes($dest)) -eq [Convert]::ToBase64String($grepBytes)) 'actual grep launcher native pipeline remains byte-exact and ANSI-free'
    } else {
        'NOT APPLICABLE: host byte-stream pipelines require PowerShell 7.4+'
    }
    Assert-ColorNative ([Environment]::GetEnvironmentVariable('LS_COLORS') -eq $beforeLsColors -and [Environment]::GetEnvironmentVariable('GREP_COLORS') -eq $beforeGrepColors) 'palettes never mutate the calling session environment'
} finally {
    Remove-Module UnixPS
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unsafe fixture cleanup'
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
'Native color interoperability checks completed.'
