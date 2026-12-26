# SPDX-License-Identifier: GPL-3.0-or-later
function lscpu {
    $tokens = $args
    Invoke-UnixPSCommand 'lscpu' -Invocation $MyInvocation -Body {
        $spec = Get-UnixPSCommonOptions
        $spec['J'] = 'json'
        $p = Read-UnixPSArguments $tokens $spec
        if ($p.Options['help']) {
            Write-UnixPSHelp 'lscpu' 'Display Windows processor inventory and per-socket topology.' '[options]' '    -J, --json         JSON output, including available WMI details' -Presentation
            return
        }
        Assert-UnixPSNoOperands $p
        $rows = @(foreach ($cpu in @(Get-UnixPSCim 'Win32_Processor')) {
            $architecture = switch ([int]$cpu.Architecture) {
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
                    "Windows architecture $($cpu.Architecture)"
                }
            }
            [pscustomobject][ordered]@{
                Socket = $cpu.DeviceID
                Architecture = $architecture
                Manufacturer = $cpu.Manufacturer
                Model = $cpu.Name.Trim()
                Cores = $cpu.NumberOfCores
                LogicalProcessors = $cpu.NumberOfLogicalProcessors
                MaxClockMHz = $cpu.MaxClockSpeed
                AddressBits = Get-UnixPSProperty $cpu 'AddressWidth'
                DataBits = Get-UnixPSProperty $cpu 'DataWidth'
                EnabledCores = Get-UnixPSProperty $cpu 'NumberOfEnabledCore'
                CurrentClockMHz = Get-UnixPSProperty $cpu 'CurrentClockSpeed'
                L2CacheKiB = Get-UnixPSProperty $cpu 'L2CacheSize'
                L3CacheKiB = Get-UnixPSProperty $cpu 'L3CacheSize'
                SocketDesignation = Get-UnixPSProperty $cpu 'SocketDesignation'
                VirtualizationFirmwareEnabled = Get-UnixPSProperty $cpu 'VirtualizationFirmwareEnabled'
                VMMonitorModeExtensions = Get-UnixPSProperty $cpu 'VMMonitorModeExtensions'
                SecondLevelAddressTranslationExtensions = Get-UnixPSProperty $cpu 'SecondLevelAddressTranslationExtensions'
            }
        })
        if ($p.Options['json']) {
            Write-UnixPSData $rows @() $p.Options
            return
        }
        $summary = [pscustomobject][ordered]@{
            Architecture = (@($rows.Architecture | Select-Object -Unique) -join ', ')
            'CPU(s)' = ($rows | Measure-Object LogicalProcessors -Sum).Sum
            'Socket(s)' = $rows.Count
        }
        Write-UnixPSData @($summary) @() $p.Options -KeyValue
        $labels = @{
            Socket = 'Socket'
            Manufacturer = 'Vendor (Windows)'
            Model = 'Model name'
            Cores = 'Core(s) in socket'
            LogicalProcessors = 'CPU(s) in socket'
            MaxClockMHz = 'CPU max MHz (WMI)'
            CurrentClockMHz = 'CPU MHz (WMI)'
            AddressBits = 'Address width (bits)'
            DataBits = 'Data width (bits)'
            EnabledCores = 'Enabled cores (WMI)'
            L2CacheKiB = 'L2 cache (KiB, SMBIOS)'
            L3CacheKiB = 'L3 cache (KiB, SMBIOS)'
            SocketDesignation = 'Socket designation'
            VirtualizationFirmwareEnabled = 'Firmware virtualization (WMI)'
            VMMonitorModeExtensions = 'VM monitor extensions (WMI)'
            SecondLevelAddressTranslationExtensions = 'SLAT extensions (WMI)'
        }
        foreach ($row in $rows) {
            ''
            $columns = @('Socket', 'Manufacturer', 'Model', 'Cores', 'LogicalProcessors')
            if ($p.Options['verbose'] -or $script:Config.Appearance.Verbose) {
                $columns += @('AddressBits', 'DataBits', 'EnabledCores', 'CurrentClockMHz', 'MaxClockMHz', 'L2CacheKiB', 'L3CacheKiB', 'SocketDesignation', 'VirtualizationFirmwareEnabled', 'VMMonitorModeExtensions', 'SecondLevelAddressTranslationExtensions')
            }
            Write-UnixPSData @($row | Select-Object $columns) @() $p.Options -KeyValue -Labels $labels -Roles @{
                Socket = 'Primary'
                Model = 'Primary'
                Manufacturer = 'Reference'
            }
        }
    }
}
