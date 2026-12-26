# SPDX-License-Identifier: GPL-3.0-or-later
# Hardware queries and native compilation are deferred until the command is used.
# Explicit script scope keeps lazy helpers available after the first call returns.
$script:SysInfoGraphicsType = $null
function script:Get-UnixPSGraphicsAdapters {
    if (-not $script:SysInfoGraphicsType) {
        $path = Join-Path $script:UnixPSRoot 'native/graphics.cs'
        $hash = (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash
        $name = "UnixPS.GraphicsInventory_$hash"
        if (-not ($name -as [type])) {
            Add-Type -TypeDefinition ([IO.File]::ReadAllText($path).Replace('GraphicsInventory', "GraphicsInventory_$hash"))
        }
        $script:SysInfoGraphicsType = $name -as [type]
    }
    $script:SysInfoGraphicsType.GetMethod('Read').Invoke($null, @())
}
function script:Get-UnixPSSpecText($Value) {
    if ($null -eq $Value) {
        return $null
    }
    $text = ([string]$Value -replace '\x1b\[[0-?]*[ -/]*[@-~]', '' -replace '[\x00-\x1f\x7f-\x9f]', ' ').Trim()
    if (-not $text -or $text -in @('Unknown', 'None', 'Not Applicable', 'Not Specified', 'Default string', 'To Be Filled By O.E.M.', 'System Product Name', 'Base Board Product Name', 'Base Board Manufacturer')) {
        return $null
    }
    $text
}
function script:Get-UnixPSSpecNumber($Value, [switch]$AllowZero) {
    [uint64]$number = 0
    if ($null -ne $Value -and [uint64]::TryParse([string]$Value, [ref]$number) -and ($AllowZero -or $number -gt 0)) {
        $number
    }
    else {
        $null
    }
}
function script:Format-UnixPSSpecSize($Bytes, [switch]$Decimal) {
    if ($null -eq $Bytes) {
        return 'unknown'
    }
    $value = [double]$Bytes
    $index = 0
    $divisor = if ($Decimal) {
        1000
    } else {
        1024
    }
    $units = if ($Decimal) {
        @('B', 'KB', 'MB', 'GB', 'TB', 'PB')
    } else {
        @('B', 'KiB', 'MiB', 'GiB', 'TiB', 'PiB')
    }
    while ($value -ge $divisor -and $index -lt $units.Count-1) {
        $value /= $divisor
        $index++
    }
    $value.ToString('0.##', [Globalization.CultureInfo]::InvariantCulture)+' '+$units[$index]
}
function script:Get-UnixPSSpecCim($Class) {
    try {
        @(Get-UnixPSCim $Class)
    } catch {
        Write-Verbose "sysinfo: $Class information is unavailable."
    }
}
function script:Get-UnixPSSpecMemoryType($Module) {
    $types = @{
        20 = 'DDR'
        21 = 'DDR2'
        22 = 'DDR2 FB-DIMM'
        24 = 'DDR3'
        26 = 'DDR4'
        27 = 'LPDDR'
        28 = 'LPDDR2'
        29 = 'LPDDR3'
        30 = 'LPDDR4'
        34 = 'DDR5'
        35 = 'LPDDR5'
        17 = 'SDRAM'
    }
    $code = Get-UnixPSProperty $Module 'SMBIOSMemoryType'
    if ($null -eq $code -or [int]$code -in @(0, 1, 2)) {
        $code = Get-UnixPSProperty $Module 'MemoryType'
    }
    if ($null -ne $code -and $types.ContainsKey([int]$code)) {
        $types[[int]$code]
    }
    else {
        $null
    }
}
function script:Get-UnixPSSpecRate($Value) {
    $number = Get-UnixPSSpecNumber $Value
    if ($number -and $number -notin @(65535, 4294967295)) {
        $number
    }
    else {
        $null
    }
}
function script:Get-UnixPSSpecPartitions($Disk) {
    $fallback = @(Get-UnixPSSpecCim 'Win32_Volume')
    foreach ($part in @(Get-Partition -DiskNumber $Disk.Number -ErrorAction Stop | Sort-Object PartitionNumber)) {
        $volumes = @()
        try {
            $volumes = @(Get-Volume -Partition $part -ErrorAction Stop)
        } catch {
            Write-Verbose 'sysinfo: partition volume metadata unavailable.'
        }
        $paths = @(Get-UnixPSProperty $part 'AccessPaths')
        $matches = @($fallback | Where-Object {
            (Get-UnixPSProperty $_ 'DeviceID') -in $paths
        })
        $fs = @($volumes | ForEach-Object {
            Get-UnixPSSpecText (Get-UnixPSProperty $_ 'FileSystemType')
        } | Where-Object {
            $_
        })
        if (-not $fs.Count) {
            $fs = @($matches | ForEach-Object {
                Get-UnixPSSpecText (Get-UnixPSProperty $_ 'FileSystem')
            } | Where-Object {
                $_
            })
        }
        $mounts = @($paths | Where-Object {
            $_ -match '^[A-Za-z]:\\'
        } | ForEach-Object {
            Get-UnixPSSpecText $_
        } | Where-Object {
            $_
        })
        $letter = Get-UnixPSSpecText (Get-UnixPSProperty $part 'DriveLetter')
        if ($letter -match '^[A-Za-z]$') {
            $mounts += ($letter+':\')
        }
        [pscustomobject][ordered]@{
            Number = $part.PartitionNumber
            CapacityBytes = Get-UnixPSSpecNumber (Get-UnixPSProperty $part 'Size')
            FileSystem = ($fs | Select-Object -Unique) -join ', '
            MountPoints = @($mounts | Select-Object -Unique)
        }
    }
}
function script:Get-UnixPSSpecReport([bool]$Full, [bool]$Partitions) {
    $cpus = @(foreach ($cpu in @(Get-UnixPSSpecCim 'Win32_Processor')) {
        $row = [ordered]@{
            Model = Get-UnixPSSpecText (Get-UnixPSProperty $cpu 'Name')
        }
        if ($Full) {
            $arch = Get-UnixPSProperty $cpu 'Architecture'
            $row.Architecture = if ($null -eq $arch) {
                $null
            } else {
                switch ([int]$arch) {
                    0 {
                        'i686'
                    }
                    5 {
                        'ARM'
                    }
                    6 {
                        'IA64'
                    }
                    9 {
                        'x86_64'
                    }
                    12 {
                        'aarch64'
                    }
                    default {
                        $null
                    }
                }
            }
            $row.Cores = Get-UnixPSSpecNumber (Get-UnixPSProperty $cpu 'NumberOfCores')
            $row.LogicalProcessors = Get-UnixPSSpecNumber (Get-UnixPSProperty $cpu 'NumberOfLogicalProcessors')
            $row.MaxClockMHz = Get-UnixPSSpecNumber (Get-UnixPSProperty $cpu 'MaxClockSpeed')
        }
        [pscustomobject]$row
    })
    $gpus = @()
    $graphicsSource = 'DXGI'
    try {
        $adapters = @(Get-UnixPSGraphicsAdapters)
    } catch {
        $adapters = @(Get-UnixPSSpecCim 'Win32_VideoController')
        $graphicsSource = 'CIM (memory unavailable)'
    }
    $gpus = @(foreach ($gpu in $adapters) {
        $row = [ordered]@{
            Model = Get-UnixPSSpecText (Get-UnixPSProperty $gpu $(if ($graphicsSource -eq 'DXGI') {
                'Model'
            } else {
                'Name'
            }))
        }
        if ($Full) {
            foreach ($field in @('DedicatedVideoMemoryBytes', 'DedicatedSystemMemoryBytes', 'SharedSystemMemoryBytes')) {
                $row[$field] = if ($graphicsSource -eq 'DXGI') {
                    Get-UnixPSSpecNumber (Get-UnixPSProperty $gpu $field) -AllowZero
                } else {
                    $null
                }
            }
            $row.MemorySource = $graphicsSource
        }
        [pscustomobject]$row
    })
    $modules = @(foreach ($module in @(Get-UnixPSSpecCim 'Win32_PhysicalMemory')) {
        [pscustomobject][ordered]@{
            CapacityBytes = Get-UnixPSSpecNumber (Get-UnixPSProperty $module 'Capacity')
            Type = Get-UnixPSSpecMemoryType $module
            ConfiguredTransferRateMTs = Get-UnixPSSpecRate (Get-UnixPSProperty $module 'ConfiguredClockSpeed')
            RatedTransferRateMTs = Get-UnixPSSpecRate (Get-UnixPSProperty $module 'Speed')
        }
    })
    $installed = $null
    if ($modules.Count -and @($modules | Where-Object {
        $null -eq $_.CapacityBytes
    }).Count -eq 0) {
        $installed = [uint64](($modules | Measure-Object CapacityBytes -Sum).Sum)
    }
    $os = @(Get-UnixPSSpecCim 'Win32_OperatingSystem')
    $usable = $null
    if ($os.Count) {
        $visible = Get-UnixPSSpecNumber (Get-UnixPSProperty $os[0] 'TotalVisibleMemorySize')
        if ($visible) {
            $usable = [uint64]$visible*1024
        }
    }
    $ram = [ordered]@{
        InstalledBytes = $installed
        UsableBytes = $usable
        Types = @($modules | ForEach-Object Type | Where-Object {
            $_
        } | Select-Object -Unique)
        ConfiguredTransferRatesMTs = @($modules | ForEach-Object ConfiguredTransferRateMTs | Where-Object {
            $_
        } | Select-Object -Unique)
    }
    if ($Full) {
        $ram.Modules = $modules
    }
    $boards = @(foreach ($board in @(Get-UnixPSSpecCim 'Win32_BaseBoard')) {
        $manufacturer = Get-UnixPSSpecText (Get-UnixPSProperty $board 'Manufacturer')
        $product = Get-UnixPSSpecText (Get-UnixPSProperty $board 'Product')
        if ($product) {
            [pscustomobject][ordered]@{
                Manufacturer = $manufacturer
                Product = $product
            }
        }
    })
    $physical = @()
    try {
        $physical = @(Get-PhysicalDisk -ErrorAction Stop)
    } catch {
        Write-Verbose 'sysinfo: physical storage unavailable.'
    }
    $disks = @()
    if ($Partitions) {
        try {
            $disks = @(Get-Disk -ErrorAction Stop)
        } catch {
            Write-Verbose 'sysinfo: partition disk association unavailable.'
        }
    }
    $index = 0
    $storage = @(foreach ($disk in $physical) {
        $index++
        $media = Get-UnixPSProperty $disk 'MediaType'
        $media = switch ([string]$media) {
            '3' {
                'HDD'
            }
            '4' {
                'SSD'
            }
            '5' {
                'SCM'
            }
            'HDD' {
                'HDD'
            }
            'SSD' {
                'SSD'
            }
            'SCM' {
                'SCM'
            }
            default {
                $null
            }
        }
        $row = [ordered]@{
            Index = $index
            CapacityBytes = Get-UnixPSSpecNumber (Get-UnixPSProperty $disk 'Size')
            MediaType = $media
        }
        if ($Full) {
            $row.Model = Get-UnixPSSpecText (Get-UnixPSProperty $disk 'FriendlyName')
            $bus = Get-UnixPSSpecText (Get-UnixPSProperty $disk 'BusType')
            $row.BusType = if ($bus -eq '0') {
                $null
            } else {
                $bus
            }
        }
        if ($Partitions) {
            # IDs are transient association keys, never report fields. Require a
            # unique match on both sides; physical DeviceId is not DiskNumber.
            $unique = Get-UnixPSProperty $disk 'UniqueId'
            $matched = @($disks | Where-Object {
                $unique -and (Get-UnixPSProperty $_ 'UniqueId') -eq $unique -and (Get-UnixPSProperty $_ 'Size') -eq $row.CapacityBytes
            })
            $physicalMatches = @($physical | Where-Object {
                $unique -and (Get-UnixPSProperty $_ 'UniqueId') -eq $unique -and (Get-UnixPSProperty $_ 'Size') -eq $row.CapacityBytes
            })
            $row.DiskNumber = $null
            $row.Partitions = $null
            if ($matched.Count -eq 1 -and $physicalMatches.Count -eq 1) {
                $row.DiskNumber = $matched[0].Number
                try {
                    $row.Partitions = @(Get-UnixPSSpecPartitions $matched[0])
                } catch {
                    Write-Verbose 'sysinfo: partition information unavailable.'
                }
            }
        }
        [pscustomobject]$row
    })
    [pscustomobject][ordered]@{
        CPU = $cpus
        GPU = $gpus
        RAM = [pscustomobject]$ram
        Motherboard = $boards
        Storage = $storage
    }
}
function script:Format-UnixPSSpecMemory($Module) {
    $parts = @((Format-UnixPSSpecSize $Module.CapacityBytes))
    if ($Module.Type) {
        $parts += $Module.Type
    }
    if ($Module.ConfiguredTransferRateMTs) {
        $parts += ('@ '+$Module.ConfiguredTransferRateMTs+' MT/s')
    }
    elseif ($Module.RatedTransferRateMTs) {
        $parts += ('(rated '+$Module.RatedTransferRateMTs+' MT/s)')
    }
    $parts -join ' '
}
function script:Get-UnixPSSpecLines($Report, [bool]$Full, [bool]$Partitions) {
    $rows = [Collections.Generic.List[object]]::new()
    $cpuValues = @(foreach ($cpu in $Report.CPU) {
        $text = if ($cpu.Model) {
            $cpu.Model
        } else {
            'unknown'
        }
        if ($Full) {
            $details = @()
            if ($cpu.Architecture) {
                $details += $cpu.Architecture
            }
            if ($cpu.Cores) {
                $details += "$($cpu.Cores) cores"
            }
            if ($cpu.LogicalProcessors) {
                $details += "$($cpu.LogicalProcessors) logical processors"
            }
            if ($cpu.MaxClockMHz) {
                $details += "reported max $($cpu.MaxClockMHz) MHz"
            }
            if ($details.Count) {
                $text += ' ('+($details -join '; ')+')'
            }
        }
        $text
    })
    if (-not $cpuValues.Count) {
        $cpuValues = @('unknown')
    }
    foreach ($value in $cpuValues) {
        $rows.Add([pscustomobject]@{
            Label = 'CPU'
            Text = $value
        })
    }
    $gpuValues = @(foreach ($gpu in $Report.GPU) {
        $text = if ($gpu.Model) {
            $gpu.Model
        } else {
            'unknown'
        }
        if ($Full) {
            $text += ' (dedicated video '+(Format-UnixPSSpecSize $gpu.DedicatedVideoMemoryBytes)+'; dedicated system '+(Format-UnixPSSpecSize $gpu.DedicatedSystemMemoryBytes)+'; shared limit '+(Format-UnixPSSpecSize $gpu.SharedSystemMemoryBytes)+')'
        }
        $text
    })
    if (-not $gpuValues.Count) {
        $gpuValues = @('unknown')
    }
    foreach ($value in $gpuValues) {
        $rows.Add([pscustomobject]@{
            Label = 'GPU'
            Text = $value
        })
    }
    $ram = $Report.RAM
    $text = if ($null -ne $ram.InstalledBytes) {
        Format-UnixPSSpecSize $ram.InstalledBytes
    } else {
        'installed unknown'
    }
    if ($ram.Types.Count) {
        $text += ' '+($ram.Types -join '/')
    }
    if ($ram.ConfiguredTransferRatesMTs.Count) {
        $text += ' @ '+($ram.ConfiguredTransferRatesMTs -join '/')+' MT/s'
    }
    if ($null -ne $ram.UsableBytes -and $ram.UsableBytes -ne $ram.InstalledBytes) {
        $text += ' ('+(Format-UnixPSSpecSize $ram.UsableBytes)+' usable)'
    }
    $rows.Add([pscustomobject]@{
        Label = 'RAM'
        Text = $text
    })
    if ($Full) {
        foreach ($group in @($ram.Modules | Group-Object CapacityBytes, Type, ConfiguredTransferRateMTs, RatedTransferRateMTs)) {
            $rows.Add([pscustomobject]@{
                Label = ''
                Text = ([string]$group.Count+' x '+(Format-UnixPSSpecMemory $group.Group[0]))
            })
        }
    }
    foreach ($board in $Report.Motherboard) {
        $rows.Add([pscustomobject]@{
            Label = 'Motherboard'
            Text = (@($board.Manufacturer, $board.Product | Where-Object {
                $_
            }) -join ' ')
        })
    }
    if (-not $Report.Storage.Count) {
        $rows.Add([pscustomobject]@{
            Label = 'Storage'
            Text = 'unknown'
        })
    }
    elseif (-not $Full -and -not $Partitions) {
        foreach ($group in @($Report.Storage | Group-Object CapacityBytes, MediaType)) {
            $disk = $group.Group[0]
            $kind = if ($disk.MediaType) {
                $disk.MediaType
            } else {
                'media unknown'
            }
            $text = (Format-UnixPSSpecSize $disk.CapacityBytes -Decimal)+' '+$kind
            if ($group.Count -gt 1) {
                $text = [string]$group.Count+' x '+$text
            }
            $rows.Add([pscustomobject]@{
                Label = 'Storage'
                Text = $text
            })
        }
    } else {
        foreach ($disk in $Report.Storage) {
            $text = 'Device '+$disk.Index+': '+(Format-UnixPSSpecSize $disk.CapacityBytes -Decimal)
            if ($disk.MediaType) {
                $text += ' '+$disk.MediaType
            }
            if ($Full) {
                if ($disk.Model) {
                    $text += '; '+$disk.Model
                }
                if ($disk.BusType) {
                    $text += '; '+$disk.BusType
                }
            }
            $rows.Add([pscustomobject]@{
                Label = 'Storage'
                Text = $text
            })
            if ($Partitions) {
                if ($null -eq $disk.Partitions) {
                    $rows.Add([pscustomobject]@{
                        Label = ''
                        Text = '  partitions unavailable (no verified disk association or provider data)'
                    })
                }
                elseif (-not $disk.Partitions.Count) {
                    $rows.Add([pscustomobject]@{
                        Label = ''
                        Text = '  no partitions reported'
                    })
                }
                else {
                    foreach ($part in $disk.Partitions) {
                        $rows.Add([pscustomobject]@{
                            Label = ''
                            Text = ('  Partition '+$part.Number+': '+(Format-UnixPSSpecSize $part.CapacityBytes -Decimal)+'; '+$(if ($part.FileSystem) {
                                $part.FileSystem
                            } else {
                                'filesystem unknown'
                            })+'; '+$(if ($part.MountPoints.Count) {
                                $part.MountPoints -join ', '
                            } else {
                                'unmounted'
                            }))
                        })
                    }
                }
            }
        }
    }
    $rows.ToArray()
}
function script:Set-UnixPSSpecClipboard([string]$Text) {
    try {
        Set-Clipboard -Value $Text -ErrorAction Stop
    } catch {
        throw 'clipboard is unavailable; the report can be redirected to a file instead'
    }
}
