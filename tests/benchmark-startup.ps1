# SPDX-License-Identifier: GPL-3.0-or-later
param([ValidateRange(3, 50)][int]$Samples = 7, [string]$OutputPath, [string]$ModuleRoot, [switch]$MeasureCompilation)
$ErrorActionPreference = 'Stop'
$root = if ($ModuleRoot) {
    [IO.Path]::GetFullPath($ModuleRoot)
} else {
    Split-Path $PSScriptRoot -Parent
}
$hostPath = (Get-Process -Id $PID).Path
$fixture = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
$null = New-Item -ItemType Directory -Path $fixture
try {
    $probe = Join-Path $fixture 'probe.ps1'
    $code = @'
param($Root,$Mode,$CompilationCache)
$ErrorActionPreference='Stop'
$manifest=Join-Path $Root 'UnixPS.psd1'
$timer=[Diagnostics.Stopwatch]::StartNew()
Import-Module $manifest -NoClobber -DisableNameChecking -ArgumentList $Mode
$cold=$timer.Elapsed.TotalMilliseconds
$module=Get-Module UnixPS
$discovery=@(Get-Command -Module UnixPS).Count
$all=@(Get-Command -Module UnixPS -All).Count
$importStages=& $module {
    $copy=[ordered]@{}
    if (Get-Variable StartupTimings -Scope Script -ErrorAction SilentlyContinue) { foreach($key in $script:StartupTimings.Keys) { $copy[$key]=$script:StartupTimings[$key] } }
    $copy
}
$stages=& $module {
    $result=[ordered]@{}
    $result.ConfigurationAndTheme=(Measure-Command { $null=Read-UnixPSConfiguration }).TotalMilliseconds
    $result.Theme=(Measure-Command { $null=Read-UnixPSTheme $script:Config.Appearance.Theme }).TotalMilliseconds
    $result.Discovery=(Measure-Command { $null=Find-UnixPSCoreutils }).TotalMilliseconds
    $result.CommandRegistration=(Measure-Command {
        foreach($folder in @('shell','system','process')) {
            Get-ChildItem (Join-Path $script:UnixPSRoot "commands/$folder") -Filter '*.ps1' | ForEach-Object { . $_.FullName }
        }
    }).TotalMilliseconds
    $result
}
if ($CompilationCache) {
    $compilation=& $module {
        param($cache)
        $ls=Find-UnixPSCoreutils | Where-Object BaseName -eq ls
        $miss=(Measure-Command { $null=New-UnixPSNativeColorLauncher ls $ls.FullName $cache }).TotalMilliseconds
        $hit=(Measure-Command { $null=New-UnixPSNativeColorLauncher ls $ls.FullName $cache }).TotalMilliseconds
        [ordered]@{CacheMissCompileMs=$miss;CacheHitMs=$hit}
    } $CompilationCache
} else { $compilation=@{} }
Remove-Module UnixPS
$timer.Restart()
Import-Module $manifest -NoClobber -DisableNameChecking -ArgumentList $Mode
$warm=$timer.Elapsed.TotalMilliseconds
Remove-Module UnixPS
[pscustomobject]@{Mode=$Mode;FreshProcessImportMs=$cold;SameProcessReimportMs=$warm;DiscoveryCount=$discovery;DiscoveryAllCount=$all;Stages=$stages;ImportStages=$importStages;Compilation=$compilation} | ConvertTo-Json -Depth 5 -Compress
'@
    [IO.File]::WriteAllText($probe, $code, [Text.UTF8Encoding]::new($false))
    $rows = @()
    foreach ($mode in @('Native', 'Unix')) {
        for ($i = 0;$i -lt $Samples;$i++) {
            $compilationCache = if ($MeasureCompilation -and $mode -eq 'Unix' -and $i -eq 0) {
                Join-Path $fixture 'compile-miss'
            } else {
                ''
            }
            $json = & $hostPath -NoProfile -NonInteractive -ExecutionPolicy Bypass -File $probe $root $mode $compilationCache
            if ($LASTEXITCODE) {
                throw "Benchmark child failed: $mode"
            }
            $rows += ($json | ConvertFrom-Json)
        }
    }
    $report = [pscustomobject]@{
        HostVersion = $PSVersionTable.PSVersion.ToString()
        Root = $root
        Samples = $Samples
        Utc = [DateTime]::UtcNow.ToString('o')
        Definition = 'NoProfile fresh-process first import and same-process reimport; OS file cache is not flushed; existing native launcher cache retained. Stage probes run after import and overlap configuration/theme.'
        Measurements = $rows
    }
    if ($OutputPath) {
        [IO.File]::WriteAllText([IO.Path]::GetFullPath($OutputPath), ($report | ConvertTo-Json -Depth 7), [Text.UTF8Encoding]::new($false))
    }
    foreach ($mode in @('Native', 'Unix')) {
        $values = @($rows | Where-Object Mode -eq $mode)
        $first = @($values.FreshProcessImportMs | Sort-Object)
        $warm = @($values.SameProcessReimportMs | Sort-Object)
        [pscustomobject]@{
            HostVersion = $report.HostVersion
            Mode = $mode
            FreshMedianMs = [Math]::Round($first[[int][Math]::Floor($first.Count/2)], 2)
            WarmMedianMs = [Math]::Round($warm[[int][Math]::Floor($warm.Count/2)], 2)
            DiscoveryCount = $values[0].DiscoveryCount
            DiscoveryAllCount = $values[0].DiscoveryAllCount
        }
    }
} finally {
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (-not $resolved.StartsWith([IO.Path]::GetFullPath($PSScriptRoot)+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Unsafe benchmark cleanup'
    }
    Remove-Item -LiteralPath $resolved -Recurse -Force
}
