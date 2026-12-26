# SPDX-License-Identifier: GPL-3.0-or-later
$root = Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $root 'UnixPS.psd1') -Force -DisableNameChecking -NoClobber -ArgumentList Native
InModuleScope UnixPS {
    if ($script:SysInfoLoaded -or $null -ne ('UnixPS.GraphicsInventory' -as [type])) {
        throw 'Import eagerly initialized hardware reporting.'
    }
    . (Join-Path $script:UnixPSRoot 'private/sysinfo.ps1')
    $script:SysInfoLoaded = $true
    # Pester 3 cannot proxy Storage's generated enum types, and its partition
    # binder requires live CIM objects. Test-local signatures isolate providers.
    function script:Get-PhysicalDisk {
        param($ErrorAction)
    }
    function script:Get-Disk {
        param($ErrorAction)
    }
    function script:Get-Partition {
        param($DiskNumber, $ErrorAction)
    }
    function script:Get-Volume {
        param($Partition, $ErrorAction)
    }
    Describe 'Shareable hardware specifications' {
        BeforeEach {
            Mock Get-UnixPSCim {
                param($Class)
                switch ($Class) {
                    'Win32_Processor' {
                        1..2 | ForEach-Object {
                            [pscustomobject]@{
                                Name = "Fixture CPU $_"
                                Architecture = 9
                                NumberOfCores = 8
                                NumberOfLogicalProcessors = 16
                                MaxClockSpeed = 4200
                                ProcessorId = 'PRIVATE-SECRET'
                            }
                        }
                    }
                    'Win32_PhysicalMemory' {
                        1..2 | ForEach-Object {
                            [pscustomobject]@{
                                Capacity = 8GB
                                SMBIOSMemoryType = 34
                                ConfiguredClockSpeed = 5600
                                Speed = 6000
                                SerialNumber = 'PRIVATE-SECRET'
                            }
                        }
                    }
                    'Win32_OperatingSystem' {
                        [pscustomobject]@{
                            TotalVisibleMemorySize = 15GB/1KB
                            Caption = 'PRIVATE-SECRET'
                            RegisteredUser = 'PRIVATE-SECRET'
                        }
                    }
                    'Win32_BaseBoard' {
                        [pscustomobject]@{
                            Manufacturer = 'Fixture'
                            Product = 'Board'
                            SerialNumber = 'PRIVATE-SECRET'
                        }
                    }
                    'Win32_VideoController' {
                        [pscustomobject]@{
                            Name = 'Fallback GPU'
                            AdapterRAM = 4294967295
                            PNPDeviceID = 'PRIVATE-SECRET'
                        }
                    }
                    'Win32_Volume' {
                        [pscustomobject]@{
                            DeviceID = 'PRIVATE-SECRET'
                            FileSystem = 'FAT32'
                            Label = 'PRIVATE-SECRET'
                        }
                    }
                }
            }
            Mock Get-UnixPSGraphicsAdapters {
                @([pscustomobject]@{
                    Model = 'Fixture GPU'
                    DedicatedVideoMemoryBytes = 12GB
                    DedicatedSystemMemoryBytes = 0
                    SharedSystemMemoryBytes = 8GB
                }, [pscustomobject]@{
                    Model = 'Second GPU'
                    DedicatedVideoMemoryBytes = 0
                    DedicatedSystemMemoryBytes = 0
                    SharedSystemMemoryBytes = 8GB
                })
            }
            Mock Get-PhysicalDisk {
                @([pscustomobject]@{
                    FriendlyName = 'Fixture SSD'
                    Size = 512000000000
                    MediaType = 'SSD'
                    BusType = 'NVMe'
                    UniqueId = 'PRIVATE-SECRET'
                    DeviceId = 99
                    SerialNumber = 'PRIVATE-SECRET'
                }, [pscustomobject]@{
                    FriendlyName = 'Fixture HDD'
                    Size = 2000000000000
                    MediaType = 'HDD'
                    BusType = 'SATA'
                    UniqueId = 'unmapped'
                    DeviceId = 0
                })
            }
            Mock Get-Disk {
                [pscustomobject]@{
                    Number = 7
                    UniqueId = 'PRIVATE-SECRET'
                    Size = 512000000000
                }
            }
            Mock Get-Partition {
                @([pscustomobject]@{
                    PartitionNumber = 1
                    Size = 500000000000
                    AccessPaths = @('C:\', 'PRIVATE-SECRET')
                    DriveLetter = 'C'
                }, [pscustomobject]@{
                    PartitionNumber = 2
                    Size = 12000000000
                    AccessPaths = @('PRIVATE-SECRET')
                    DriveLetter = $null
                })
            }
            Mock Get-Volume {
                param($Partition) if ($Partition.PartitionNumber -eq 1) {
                    [pscustomobject]@{
                        FileSystemType = 'NTFS'
                        FileSystemLabel = 'PRIVATE-SECRET'
                    }
                }
            }
            Mock Set-Clipboard {
                param($Value) $script:CopiedSpec = $Value
            }
        }
        It 'reports only five hardware categories and concise storage by default' {
            $data = sysinfo --json | ConvertFrom-Json
            ($data.PSObject.Properties.Name -join ',') | Should Be 'CPU,GPU,RAM,Motherboard,Storage'
            $data.CPU.Count | Should Be 2
            $data.GPU.Count | Should Be 2
            $data.Storage.Count | Should Be 2
            ($data.Storage[0].PSObject.Properties.Name -join ',') | Should Be 'Index,CapacityBytes,MediaType'
            $data.RAM.InstalledBytes | Should Be 16GB
            $data.RAM.UsableBytes | Should Be 15GB
            $data.RAM.Types[0] | Should Be 'DDR5'
            $data.RAM.ConfiguredTransferRatesMTs[0] | Should Be 5600
            $text = sysinfo --plain | Out-String
            $text | Should Match '512 GB SSD'
            $text | Should Not Match 'Fixture SSD|Partition|PRIVATE-SECRET'
            Assert-MockCalled Get-Disk -Times 0 -Exactly -Scope It
            Assert-MockCalled Get-Partition -Times 0 -Exactly -Scope It
        }
        It 'preserves 64-bit GPU memory and separates shared limits from dedicated memory' {
            $data = sysinfo --full --json | ConvertFrom-Json
            $data.GPU[0].DedicatedVideoMemoryBytes | Should Be 12GB
            $data.GPU[1].DedicatedVideoMemoryBytes | Should Be 0
            $data.GPU[0].SharedSystemMemoryBytes | Should Be 8GB
            $data.CPU[0].Architecture | Should Be 'x86_64'
            $data.RAM.Modules.Count | Should Be 2
            (sysinfo --full --plain | Out-String) | Should Match 'dedicated video 12 GiB; dedicated system 0 B; shared limit 8 GiB'
            Assert-MockCalled Get-Partition -Times 0 -Exactly -Scope It
        }
        It 'maps partitions by verified identity rather than physical device numbers' {
            $data = sysinfo --partitions --json | ConvertFrom-Json
            $data.Storage[0].DiskNumber | Should Be 7
            $data.Storage[0].Partitions.Count | Should Be 2
            $data.Storage[0].Partitions[0].MountPoints[0] | Should Be 'C:\'
            $data.Storage[0].Partitions[0].FileSystem | Should Be 'NTFS'
            $data.Storage[0].Partitions[1].FileSystem | Should Be 'FAT32'
            $data.Storage[0].Partitions[1].MountPoints.Count | Should Be 0
            $data.Storage[1].Partitions | Should BeNullOrEmpty
            Assert-MockCalled Get-Partition -ParameterFilter {
                $DiskNumber -eq 7
            } -Times 1 -Exactly -Scope It
        }
        It 'keeps full independent of partition visibility with last flag winning' {
            foreach ($flags in @(@('--partitions', '--no-partitions'), @('--full', '--partitions', '--no-partitions'))) {
                $data = sysinfo @flags --json | ConvertFrom-Json
                ($data.Storage[0].PSObject.Properties.Name -contains 'Partitions') | Should Be $false
            }
            $data = sysinfo --no-partitions --partitions --full --json | ConvertFrom-Json
            $data.Storage[0].Partitions.Count | Should Be 2
            $data.Storage[0].Model | Should Be 'Fixture SSD'
        }
        It 'never serializes raw identifying provider properties in any report mode' {
            foreach ($flags in @(@('--json'), @('--full', '--partitions', '--json'), @('--plain', '--full', '--partitions'), @('--plain', '--copy'))) {
                (sysinfo @flags | Out-String) | Should Not Match 'PRIVATE-SECRET|SerialNumber|UUID|PNPDeviceID|ProcessorId|RegisteredUser|Caption|UniqueId|DeviceId'
            }
            $script:CopiedSpec | Should Not Match 'PRIVATE-SECRET'
        }
        It 'copies clean selected text even when terminal coloring is forced' {
            $output = sysinfo --full --partitions --copy --color=always | Out-String
            $script:CopiedSpec | Should Not Match ([string][char]27)
            $script:CopiedSpec | Should Match 'Fixture CPU|Partition 1'
            $script:CopiedSpec | Should Not Match 'PRIVATE-SECRET'
            ($output -replace '\x1b\[[0-?]*[ -/]*[@-~]', '').TrimEnd() | Should Be $script:CopiedSpec
        }
        It 'copies the exact selected JSON representation' {
            $text = @(sysinfo --full --json --copy --color=always) -join [Environment]::NewLine
            $text | Should Be $script:CopiedSpec
            $text | Should Not Match ([string][char]27)
            ($script:CopiedSpec | ConvertFrom-Json).CPU.Count | Should Be 2
        }
        It 'supports both color spellings identically in all modes' {
            foreach ($mode in @('auto', 'always', 'never')) {
                (sysinfo "--color=$mode" | Out-String) | Should Be (sysinfo "--colour=$mode" | Out-String)
            }
            (sysinfo --color=always --plain | Out-String) | Should Not Match ([string][char]27)
            (sysinfo | Out-String) | Should Not Match ([string][char]27)
        }
        It 'rejects invalid arguments before querying hardware' {
            foreach ($flags in @(@('--partitions=yes'), @('--no-partitions=no'), @('--FULL'), @('unexpected'))) {
                $null = sysinfo @flags 2>$null
                $LASTEXITCODE | Should Be 2
            }
            sysinfo --help | Out-Null
            Assert-MockCalled Get-UnixPSCim -Times 0 -Exactly -Scope It
            Assert-MockCalled Get-UnixPSGraphicsAdapters -Times 0 -Exactly -Scope It
            Assert-MockCalled Get-PhysicalDisk -Times 0 -Exactly -Scope It
        }
        It 'reports clipboard failure clearly without leaking provider errors' {
            Mock Set-Clipboard {
                throw 'PRIVATE-SECRET'
            }
            $null = sysinfo --copy 2>$null
            $LASTEXITCODE | Should Be 2
        }
        It 'does not guess GPU memory from the 32-bit CIM AdapterRAM property' {
            Mock Get-UnixPSGraphicsAdapters {
                throw 'unavailable'
            }
            $data = sysinfo --full --json | ConvertFrom-Json
            $data.GPU[0].Model | Should Be 'Fallback GPU'
            $data.GPU[0].DedicatedVideoMemoryBytes | Should BeNullOrEmpty
            $data.GPU[0].MemorySource | Should Be 'CIM (memory unavailable)'
        }
        It 'handles absent providers without inventing specifications' {
            Mock Get-UnixPSCim {
                throw 'PRIVATE-SECRET'
            }
            Mock Get-UnixPSGraphicsAdapters {
                throw 'PRIVATE-SECRET'
            }
            Mock Get-PhysicalDisk {
                throw 'PRIVATE-SECRET'
            }
            $text = sysinfo --full --partitions --plain | Out-String
            $LASTEXITCODE | Should Be 0
            $text | Should Match 'CPU: +unknown'
            $text | Should Match 'GPU: +unknown'
            $text | Should Match 'installed unknown'
            $text | Should Not Match 'Motherboard|PRIVATE-SECRET'
            (sysinfo --json | ConvertFrom-Json).RAM.InstalledBytes | Should BeNullOrEmpty
        }
        It 'retains unknown memory metadata and excludes OEM board placeholders' {
            Mock Get-UnixPSCim {
                param($Class)
                if ($Class -eq 'Win32_PhysicalMemory') {
                    @([pscustomobject]@{
                        Capacity = 8GB
                        SMBIOSMemoryType = 99
                        ConfiguredClockSpeed = 0
                        Speed = 65535
                    }, [pscustomobject]@{
                        Capacity = $null
                        SMBIOSMemoryType = 0
                        MemoryType = 0
                    })
                }
                if ($Class -eq 'Win32_BaseBoard') {
                    [pscustomobject]@{
                        Manufacturer = 'To Be Filled By O.E.M.'
                        Product = 'Default string'
                    }
                }
            }
            $data = sysinfo --full --json | ConvertFrom-Json
            $data.RAM.InstalledBytes | Should BeNullOrEmpty
            $data.RAM.Modules[0].Type | Should BeNullOrEmpty
            $data.RAM.Modules[0].ConfiguredTransferRateMTs | Should BeNullOrEmpty
            $data.RAM.Modules[0].RatedTransferRateMTs | Should BeNullOrEmpty
            $data.Motherboard.Count | Should Be 0
        }
        It 'leaves ambiguous or mismatched disk associations unavailable' {
            Mock Get-Disk {
                @([pscustomobject]@{
                    Number = 1
                    UniqueId = 'PRIVATE-SECRET'
                    Size = 512000000000
                }, [pscustomobject]@{
                    Number = 2
                    UniqueId = 'PRIVATE-SECRET'
                    Size = 512000000000
                }, [pscustomobject]@{
                    Number = 3
                    UniqueId = 'unmapped'
                    Size = 1
                })
            }
            $data = sysinfo --partitions --json | ConvertFrom-Json
            $data.Storage[0].Partitions | Should BeNullOrEmpty
            $data.Storage[1].Partitions | Should BeNullOrEmpty
            Assert-MockCalled Get-Partition -Times 0 -Exactly -Scope It
            Mock Get-PhysicalDisk {
                1..2 | ForEach-Object {
                    [pscustomobject]@{
                        Size = 512000000000
                        UniqueId = 'PRIVATE-SECRET'
                    }
                }
            }
            Mock Get-Disk {
                [pscustomobject]@{
                    Number = 1
                    UniqueId = 'PRIVATE-SECRET'
                    Size = 512000000000
                }
            }
            $data = sysinfo --partitions --json | ConvertFrom-Json
            $data.Storage[0].Partitions | Should BeNullOrEmpty
            $data.Storage[1].Partitions | Should BeNullOrEmpty
            Assert-MockCalled Get-Partition -Times 0 -Exactly -Scope It
        }
        It 'sanitizes provider control characters before formatting or copying' {
            Get-UnixPSSpecText ("GPU"+[char]27+'[31m' + "`nInjected") | Should Be 'GPU Injected'
            Get-UnixPSSpecText ('GPU'+[char]0x9b+'31m') | Should Be 'GPU 31m'
        }
    }
}
