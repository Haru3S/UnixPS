# SPDX-License-Identifier: GPL-3.0-or-later
param([switch]$Terminal, [string]$OutputDirectory)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'UnixPS.psd1') -NoClobber -DisableNameChecking -ArgumentList Native
function Assert-Spec($Condition, $Message) {
    if (-not $Condition) {
        throw $Message
    }
    "PASS: $Message"
}
$module = Get-Module UnixPS
Assert-Spec (-not (& $module {
    $script:SysInfoLoaded
})) 'import leaves hardware reporting uninitialized'
$default = sysinfo --json | ConvertFrom-Json
$full = sysinfo --full --partitions --json | ConvertFrom-Json
$cpus = @(Get-CimInstance Win32_Processor)
Assert-Spec ($default.CPU.Count -eq $cpus.Count -and ($default.CPU.Model -join '|') -eq ($cpus.Name.Trim() -join '|')) 'CPU models match live CIM'
$installed = (Get-CimInstance Win32_PhysicalMemory | Measure-Object Capacity -Sum).Sum
Assert-Spec ($default.RAM.InstalledBytes -eq $installed) 'installed RAM matches physical memory provider'
$usable = [uint64](Get-CimInstance Win32_OperatingSystem).TotalVisibleMemorySize*1024
Assert-Spec ($default.RAM.UsableBytes -eq $usable) 'usable RAM remains separate from installed RAM'
$graphics = @(& $module {
    Get-UnixPSGraphicsAdapters
})
Assert-Spec ($graphics.Count -eq $full.GPU.Count -and ($full.GPU.MemorySource | Select-Object -Unique) -eq 'DXGI') 'live graphics use DXGI rather than AdapterRAM'
for ($i = 0;$i -lt $graphics.Count;$i++) {
    Assert-Spec ($full.GPU[$i].DedicatedVideoMemoryBytes -eq $graphics[$i].DedicatedVideoMemoryBytes -and $full.GPU[$i].SharedSystemMemoryBytes -eq $graphics[$i].SharedSystemMemoryBytes) 'GPU memory matches separate DXGI fields'
}
Assert-Spec ($default.Storage.Count -eq @(Get-PhysicalDisk).Count) 'physical storage count matches Storage provider'
foreach ($disk in $full.Storage) {
    if ($null -ne $disk.Partitions) {
        Assert-Spec ($disk.Partitions.Count -eq @(Get-Partition -DiskNumber $disk.DiskNumber).Count) 'partition count matches verified operating-system disk'
    }
}
$text = @(sysinfo --plain)
$extended = @(sysinfo --full --partitions --plain)
Assert-Spec (-not (($text+$extended -join '').Contains([string][char]27))) 'plain hardware reports contain no ANSI'
Assert-Spec (($full.PSObject.Properties.Name -join ',') -eq 'CPU,GPU,RAM,Motherboard,Storage') 'report has only the five hardware categories'
if ($OutputDirectory) {
    $null = New-Item -ItemType Directory -Path $OutputDirectory -Force
    $suffix = $PSVersionTable.PSVersion.Major
    [IO.File]::WriteAllText((Join-Path $OutputDirectory "sysinfo-$suffix.txt"), ($text -join [Environment]::NewLine))
    [IO.File]::WriteAllText((Join-Path $OutputDirectory "sysinfo-full-$suffix.txt"), ($extended -join [Environment]::NewLine))
    [IO.File]::WriteAllText((Join-Path $OutputDirectory "sysinfo-$suffix.json"), ($full | ConvertTo-Json -Depth 10))
}
$text
if ($Terminal) {
    Assert-Spec (& $module {
        Test-UnixPSTerminal
    }) 'validation has an actual ANSI terminal'
    if ($null -ne $env:NO_COLOR) {
        throw 'Start the terminal child with NO_COLOR absent.'
    }
    # Reuse the live projection to isolate presentation from repeated provider costs.
    & $module {
        param($Report)
        $script:LiveSpecFixture = $Report
        function script:Get-UnixPSSpecReport {
            param($Full, $Partitions) $script:LiveSpecFixture
        }
        $script:ObservedColors = [Collections.Generic.List[bool]]::new()
        $script:SavedSpecColor = (Get-Item Function:Test-UnixPSColor).ScriptBlock
        function script:Test-UnixPSColor($Options) {
            $enabled = & $script:SavedSpecColor $Options
            $script:ObservedColors.Add([bool]$enabled)
            $enabled
        }
    } $full
    foreach ($theme in @('Default', 'Catppuccin', 'Dracula', 'Nord')) {
        & $module {
            param($Name) $script:Theme = (Read-UnixPSTheme $Name).Styles
            $script:ObservedColors.Clear()
        } $theme
        sysinfo
        Assert-Spec (& $module {
            $script:ObservedColors.Contains($true)
        }) "direct automatic color with $theme"
        $capture = sysinfo
        $pipe = sysinfo | ForEach-Object {
            $_
        }
        $json = sysinfo --json --color=always
        $never = sysinfo --color=never
        $plain = sysinfo --plain --color=always
        Assert-Spec (-not (($capture+$pipe+$json+$never+$plain -join '').Contains([string][char]27))) "captures, pipes, JSON, never and plain stay clean with $theme"
    }
    $path = Join-Path $PSScriptRoot ('.tmp-'+[guid]::NewGuid().ToString('N'))
    try {
        sysinfo > $path
        Assert-Spec (-not [IO.File]::ReadAllText($path).Contains([string][char]27)) 'redirected automatic output contains no ANSI'
    } finally {
        if (Test-Path -LiteralPath $path) {
            Remove-Item -LiteralPath $path
        }
    }
    try {
        $env:NO_COLOR = '1'
        & $module {
            $script:ObservedColors.Clear()
        }
        sysinfo
        Assert-Spec (-not (& $module {
            $script:ObservedColors.Contains($true)
        })) 'NO_COLOR suppresses automatic sysinfo color'
        $forced = sysinfo --colour=always
        Assert-Spec (($forced -join '').Contains([string][char]27)) 'explicit alternative color spelling forces styling'
    } finally {
        Remove-Item Env:NO_COLOR
    }
}
