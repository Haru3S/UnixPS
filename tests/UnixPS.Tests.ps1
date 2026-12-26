# SPDX-License-Identifier: GPL-3.0-or-later
$root = Split-Path $PSScriptRoot -Parent
$manifest = Join-Path $root 'UnixPS.psd1'
$originalType = (Get-Alias type).Definition
Import-Module $manifest -Force -DisableNameChecking -NoClobber -ArgumentList Native

Describe 'UnixPS module and shell coexistence' {
    It 'declares twelve exported functions and the correct author' {
        $data = Test-ModuleManifest $manifest
        $data.Author | Should Be 'Phoxy Fox'
        $data.ExportedFunctions.Count | Should Be 12
    }
    It 'preserves standard aliases' {
        (Get-Alias type).Definition | Should Be $originalType
        (Get-Alias ps).Definition | Should Be 'Get-Process'
        (Get-Alias kill).Definition | Should Be 'Stop-Process'
    }
    It 'provides module-qualified type despite the alias' {
        (UnixPS\type -t type) | Should Be 'Alias'
    }
    It 'shows help for every initial command' {
        foreach ($name in @('which', 'type', 'export', 'unset', 'free', 'lscpu', 'lsblk', 'lsusb', 'lspci', 'pgrep', 'watch', 'sysinfo')) {
            (& "UnixPS\$name" --help | Out-String) | Should Match 'Usage:'
            $LASTEXITCODE | Should Be 0
        }
    }
    It 'finds external PowerShell without returning aliases' {
        (UnixPS\which powershell) | Should Match 'powershell.exe$'
    }
    It 'reports a missing command and sets status 1' {
        $out = @(UnixPS\which UNIXPS_MISSING_949779 2>$null)
        $out.Count | Should Be 0
        $LASTEXITCODE | Should Be 1
    }
    It 'returns parseable discovery JSON' {
        $data = UnixPS\type --json type | ConvertFrom-Json
        $data[0].Kind | Should Be 'Alias'
    }
    It 'unloads without removing preexisting aliases' {
        Remove-Module UnixPS
        (Get-Alias type).Definition | Should Be $originalType
        Import-Module $manifest -DisableNameChecking -NoClobber -ArgumentList Native
    }
    It 'leaves prompt and input-handler definitions untouched' {
        $beforePrompt = (Get-Command prompt).Definition
        function global:PSConsoleHostReadLine {
            'UnixPS fixture input handler'
        }
        try {
            Remove-Module UnixPS
            Import-Module $manifest -DisableNameChecking -NoClobber -ArgumentList Native
            (Get-Command prompt).Definition | Should Be $beforePrompt
            PSConsoleHostReadLine | Should Be 'UnixPS fixture input handler'
        } finally {
            Remove-Item Function:\PSConsoleHostReadLine
        }
    }
}

Describe 'UnixPS environment state' {
    AfterEach {
        [Environment]::SetEnvironmentVariable('UNIXPS_TEST_949779', $null, 'Process')
    }
    It 'changes the current process and stays silent' {
        @(UnixPS\export 'UNIXPS_TEST_949779=a=b c').Count | Should Be 0
        [Environment]::GetEnvironmentVariable('UNIXPS_TEST_949779') | Should Be 'a=b c'
        @(UnixPS\unset UNIXPS_TEST_949779).Count | Should Be 0
        [Environment]::GetEnvironmentVariable('UNIXPS_TEST_949779') | Should BeNullOrEmpty
    }
    It 'validates all names before applying assignments' {
        UnixPS\export UNIXPS_TEST_949779=value 'bad-name=value' 2>$null
        $LASTEXITCODE | Should Be 2
        [Environment]::GetEnvironmentVariable('UNIXPS_TEST_949779') | Should BeNullOrEmpty
    }
    It 'rejects unsupported Bash export flags and empty values' {
        UnixPS\export -f name 2>$null
        $LASTEXITCODE | Should Be 2
        UnixPS\export 'UNIXPS_TEST_949779=' 2>$null
        $LASTEXITCODE | Should Be 2
    }
}

InModuleScope UnixPS {
    Describe 'Native color initialization failure' {
        It 'fails clearly and restores preceding aliases when a launcher cannot be built' {
            $before = (Get-Alias cat -Scope Global).Definition
            Mock Find-UnixPSCoreutils {
                @([pscustomobject]@{
                    BaseName = 'cat'
                    FullName = 'C:\fixture\cat.exe'
                }, [pscustomobject]@{
                    BaseName = 'ls'
                    FullName = 'C:\fixture\ls.exe'
                })
            }
            Mock New-UnixPSNativeColorLauncher {
                throw 'fixture compiler unavailable'
            }
            $mode = $script:Config.Compatibility.CommandMode
            try {
                $script:Config.Compatibility.CommandMode = 'Unix'
                $caught = $false
                try {
                    Initialize-UnixPSCompatibility
                } catch {
                    $caught = $_.Exception.Message -match 'compiler unavailable'
                }
                $caught | Should Be $true
                (Get-Alias cat -Scope Global).Definition | Should Be $before
            } finally {
                $script:Config.Compatibility.CommandMode = $mode
            }
        }
    }
    Describe 'Unix argument parsing' {
        It 'supports combined flags and attached values' {
            $p = Read-UnixPSArguments @('-abn0.5', '--color=never', '--', '-operand') @{
                a = 'a'
                b = 'b'
                n = 'interval:'
                color = 'color:'
            }
            $p.Options.a | Should Be $true
            $p.Options.b | Should Be $true
            $p.Options.interval | Should Be '0.5'
            $p.Options.color | Should Be 'never'
            $p.Operands[0] | Should Be '-operand'
        }
        It 'accepts a separate long option value' {
            (Read-UnixPSArguments @('--color', 'always') @{
                color = 'color:'
            }).Options.color | Should Be 'always'
        }
        It 'normalizes both long color spellings into the same canonical option' {
            foreach ($mode in @('auto', 'always', 'never')) {
                foreach ($tokens in @(@("--colour=$mode"), @('--colour', $mode))) {
                    $parsed = Read-UnixPSArguments $tokens (Get-UnixPSCommonOptions)
                    $parsed.Options.Count | Should Be 1
                    $parsed.Options.color | Should Be $mode
                    $parsed.Options.ContainsKey('colour') | Should Be $false
                }
            }
            (Get-UnixPSCommonOptions).ContainsKey('colour') | Should Be $false
        }
        It 'applies ordinary last-option precedence to mixed color spellings' {
            (Read-UnixPSArguments @('--color=always', '--colour=never') (Get-UnixPSCommonOptions)).Options.color | Should Be 'never'
            (Read-UnixPSArguments @('--colour=never', '--color=always') (Get-UnixPSCommonOptions)).Options.color | Should Be 'always'
        }
        It 'validates colour aliases identically without making options case insensitive' {
            foreach ($tokens in @(@('--colour'), @('--colour='), @('--colour=invalid'), @('--Colour=auto'))) {
                $caught = $false
                try {
                    Read-UnixPSArguments $tokens (Get-UnixPSCommonOptions) | Out-Null
                } catch {
                    $caught = $true
                }
                $caught | Should Be $true
            }
            $caught = $false
            try {
                Read-UnixPSArguments @('--colour=auto') @{
                    help = 'help'
                } | Out-Null
            } catch {
                $caught = $true
            }
            $caught | Should Be $true
        }
        It 'does not normalize operands, other option values, or child command arguments' {
            (Read-UnixPSArguments @('--', '--colour=always') (Get-UnixPSCommonOptions)).Operands[0] | Should Be '--colour=always'
            (Read-UnixPSArguments @('--value', '--colour=always') @{
                value = 'value:'
            }).Options.value | Should Be '--colour=always'
            $parsed = Read-UnixPSArguments @('ls.exe', '--colour=never') @{
                help = 'help'
            } -StopAtOperand
            $parsed.Operands[1] | Should Be '--colour=never'
        }
        It 'is case sensitive and rejects unknown options' {
            $caught = $false
            try {
                Read-UnixPSArguments @('-H') @{
                    h = 'human'
                } | Out-Null
            } catch {
                $caught = $true
            }
            $caught | Should Be $true
            $caught = $false
            try {
                Read-UnixPSArguments @('--bad') @{

                } | Out-Null
            } catch {
                $caught = $true
            }
            $caught | Should Be $true
        }
        It 'rejects missing values and values on flags' {
            $caught = $false
            try {
                Read-UnixPSArguments @('--color') @{
                    color = 'color:'
                } | Out-Null
            } catch {
                $caught = $true
            }
            $caught | Should Be $true
            $caught = $false
            try {
                Read-UnixPSArguments @('--plain=yes') @{
                    plain = 'plain'
                } | Out-Null
            } catch {
                $caught = $true
            }
            $caught | Should Be $true
            $caught = $false
            try {
                Read-UnixPSArguments @('--color=invalid') @{
                    color = 'color:'
                } | Out-Null
            } catch {
                $caught = $true
            }
            $caught | Should Be $true
        }
        It 'preserves child command options after the command operand' {
            $p = Read-UnixPSArguments @('-n1', 'cmd', '--child', '-x') @{
                n = 'interval:'
            } -StopAtOperand
            ($p.Operands -join ',') | Should Be 'cmd,--child,-x'
        }
    }

    Describe 'Presentation and configuration' {
        It 'loads an explicit external configuration without rewriting the checkout' {
            $savedPath = $script:ConfigurationPath
            $savedTheme = $script:Theme
            $savedInfo = $script:ThemeInfo
            $path = Join-Path $script:UnixPSRoot 'config.psd1'
            $original = [IO.File]::ReadAllBytes($path)
            $external = Join-Path $TestDrive 'external-config.psd1'
            [IO.File]::WriteAllText($external, ([IO.File]::ReadAllText($path).Replace("Theme = 'Catppuccin'", "Theme = 'Nord'")))
            try {
                $script:ConfigurationPath = $external
                (Read-UnixPSConfiguration).Appearance.Theme | Should Be Nord
                $script:ThemeInfo.Name | Should Be Nord
                [Convert]::ToBase64String([IO.File]::ReadAllBytes($path)) | Should Be ([Convert]::ToBase64String($original))
            } finally {
                $script:ConfigurationPath = $savedPath
                $script:Theme = $savedTheme
                $script:ThemeInfo = $savedInfo
            }
        }
        It 'retains import phase measurements when private configuration probes run later' {
            $before = $script:StartupTimings | ConvertTo-Json -Compress
            $null = Read-UnixPSConfiguration
            ($script:StartupTimings | ConvertTo-Json -Compress) | Should Be $before
            $script:StartupTimings.ConfigurationAndThemeMs -ge 0 | Should Be $true
        }
        It 'keeps help canonical while accepting the alternate spelling' {
            $help = free --help --colour=never | Out-String
            $help | Should Match '--color=WHEN'
            $help | Should Not Match '--colour'
        }
        It 'resolves every catalog profile to complete semantic foreground styles' {
            $catalog = Import-PowerShellDataFile (Join-Path $script:UnixPSRoot 'themes/catalog.psd1')
            $catalog.Profiles.Count | Should Be 4
            foreach ($themeName in $catalog.Profiles.Keys) {
                $theme = Read-UnixPSTheme $themeName
                $theme.Name | Should Be $themeName
                $theme.Styles.Count | Should Be 8
                foreach ($role in @('Primary', 'Success', 'Numeric', 'Warning', 'Error', 'Reference', 'Secondary', 'Neutral')) {
                    $theme.Styles[$role] | Should Match '^(38;2;\d+;\d+;\d+|3[0-7]|9[0-7]|39)$'
                    $theme.Palette.Colors.ContainsKey($theme.Bindings[$role]) | Should Be $true
                }
            }
        }
        It 'preserves upstream palette names, values and license notices' {
            $cat = Read-UnixPSTheme 'Catppuccin Mocha'
            $dracula = Read-UnixPSTheme Dracula
            $nord = Read-UnixPSTheme Nord
            $cat.Palette.Colors.Count | Should Be 26
            $cat.Palette.Colors.blue | Should Be '#89b4fa'
            $cat.Styles.Primary | Should Be '38;2;137;180;250'
            $dracula.Palette.Colors.Count | Should Be 12
            $dracula.Palette.Colors.Purple | Should Be '#bd93f9'
            $dracula.Palette.Colors['Current Line'] | Should Be '#44475a'
            $nord.Palette.Colors.Count | Should Be 16
            $nord.Palette.Colors.nord8 | Should Be '#88c0d0'
            foreach ($theme in @($cat, $dracula, $nord)) {
                $theme.Palette.Revision | Should Match '^[a-f0-9]{40}$'
                $theme.Palette.Source | Should Match $theme.Palette.Revision
                $theme.Palette.License | Should Be MIT
                $notice = Get-Content -Raw (Join-Path $script:UnixPSRoot "themes/licenses/$($theme.Palette.LicenseFile)")
                $notice | Should Match 'Copyright'
                $notice | Should Match 'Permission is hereby granted'
            }
        }
        It 'keeps Catppuccin aliases equivalent without changing owner configuration' {
            $before = $script:Config.Appearance.Theme
            foreach ($name in @('Catppuccin', 'catppuccin-mocha', 'Catppuccin Mocha')) {
                $theme = Read-UnixPSTheme $name
                $theme.Name | Should Be 'Catppuccin Mocha'
                $theme.Styles.Neutral | Should Be '38;2;205;214;244'
            }
            $script:Config.Appearance.Theme | Should Be $before
        }
        It 'inherits terminal foreground slots for Default and the deprecated Classic alias' {
            $theme = Read-UnixPSTheme Default
            $theme.Styles.Primary | Should Be '34'
            $theme.Styles.Neutral | Should Be '39'
            $warnings = @()
            (Read-UnixPSTheme Classic -WarningVariable warnings -WarningAction SilentlyContinue).Name | Should Be Default
            ($warnings -join '') | Should Match 'configuration has not been changed'
            $saved = $script:Theme
            try {
                $script:Theme = $theme.Styles
                (Format-UnixPSStyle hello Primary @{
                    color = 'always'
                }) | Should Be "$([char]27)[34mhello$([char]27)[0m"
                (Format-UnixPSStyle hello Neutral @{
                    color = 'always'
                }) | Should Be "$([char]27)[39mhello$([char]27)[0m"
                $native = ConvertTo-UnixPSNativePalette ls
                $native | Should Match 'di=34'
                $native | Should Match 'fi=39'
                $native | Should Not Match '38;2'
            } finally {
                $script:Theme = $saved
            }
        }
        It 'rejects removed and unknown identifiers with explicit migration guidance' {
            $before = [IO.File]::ReadAllBytes((Join-Path $script:UnixPSRoot 'config.psd1'))
            foreach ($name in @('Volcanic', 'Sakura', '../Default', 'missing')) {
                $message = ''
                try {
                    Read-UnixPSTheme $name | Out-Null
                } catch {
                    $message = $_.Exception.Message
                }
                $message | Should Match 'configuration has not been changed'
                $message | Should Match 'Default'
            }
            [Convert]::ToBase64String([IO.File]::ReadAllBytes((Join-Path $script:UnixPSRoot 'config.psd1'))) | Should Be ([Convert]::ToBase64String($before))
        }
        It 'rejects malformed colors, undefined semantic bindings and absent licensing' {
            $root = $script:UnixPSRoot
            try {
                $script:UnixPSRoot = Join-Path $TestDrive 'themes-fixture'
                $null = New-Item -ItemType Directory -Path $script:UnixPSRoot -Force
                Copy-Item -LiteralPath (Join-Path $root 'themes') -Destination $script:UnixPSRoot -Recurse
                $palettePath = Join-Path $script:UnixPSRoot 'themes/palettes/dracula.psd1'
                $original = Get-Content -Raw $palettePath
                foreach ($bad in @($original.Replace('#bd93f9', '38;5;1'), $original.Replace("'Purple' =", "'Missing' ="), $original.Replace("License = 'MIT'", "Other = 'MIT'"))) {
                    [IO.File]::WriteAllText($palettePath, $bad)
                    $caught = $false
                    try {
                        Read-UnixPSTheme Dracula | Out-Null
                    } catch {
                        $caught = $true
                    }
                    $caught | Should Be $true
                }
                [IO.File]::WriteAllText($palettePath, $original)
                Remove-Item -LiteralPath (Join-Path $script:UnixPSRoot 'themes/licenses/dracula.txt')
                $caught = $false
                try {
                    Read-UnixPSTheme Dracula | Out-Null
                } catch {
                    $caught = $_.Exception.Message -match 'license notice missing'
                }
                $caught | Should Be $true
            } finally {
                $script:UnixPSRoot = $root
            }
        }
        It 'respects plain and JSON over forced color' {
            (Format-UnixPSStyle 'hello' Primary @{
                plain = $true
                color = 'always'
            }) | Should Be 'hello'
            (Format-UnixPSStyle 'hello' Primary @{
                json = $true
                color = 'always'
            }) | Should Be 'hello'
        }
        It 'emits explicit truecolor and keeps automatic output plain' {
            (Format-UnixPSStyle 'hello' Primary @{
                color = 'always'
            }).Contains([string][char]27) | Should Be $true
            (Format-UnixPSStyle 'hello' Primary @{

            }) | Should Be 'hello'
        }
        It 'respects NO_COLOR in auto and permits an explicit always override' {
            $saved = [Environment]::GetEnvironmentVariable('NO_COLOR')
            try {
                [Environment]::SetEnvironmentVariable('NO_COLOR', '1', 'Process')
                Test-UnixPSColor @{

                } | Should Be $false
                Test-UnixPSColor @{
                    color = 'always'
                } | Should Be $true
            } finally {
                [Environment]::SetEnvironmentVariable('NO_COLOR', $saved, 'Process')
            }
        }
        It 'enables automatic color for terminal-bound output and disables it for captures' {
            $saved = [Environment]::GetEnvironmentVariable('NO_COLOR')
            try {
                Remove-Item Env:NO_COLOR -ErrorAction SilentlyContinue
                Mock Test-UnixPSOutputContext {
                    $true
                }
                Invoke-UnixPSCommand 'fixture' {
                    Test-UnixPSColor @{

                    }
                } | Should Be $true
                Invoke-UnixPSCommand 'fixture' {
                    Test-UnixPSColor @{
                        color = 'never'
                    }
                } | Should Be $false
                Mock Test-UnixPSOutputContext {
                    $false
                }
                Invoke-UnixPSCommand 'fixture' {
                    Test-UnixPSColor @{

                    }
                } | Should Be $false
                Invoke-UnixPSCommand 'fixture' {
                    Test-UnixPSColor @{
                        color = 'always'
                    }
                } | Should Be $true
            } finally {
                [Environment]::SetEnvironmentVariable('NO_COLOR', $saved, 'Process')
            }
        }
        It 'detects output consumption from syntax rather than console redirection alone' {
            foreach ($line in @('free | Out-String', '$capture = free', 'free > output.txt', '@(free)', '$(free)', '(free)')) {
                $invocation = [pscustomobject]@{
                    PipelineLength = 1
                    ScriptName = ''
                    Line = $line
                    ScriptLineNumber = 1
                    OffsetInLine = $line.IndexOf('free')+1
                }
                Test-UnixPSInvocationOutput $invocation | Should Be $false
            }
            $invocation = [pscustomobject]@{
                PipelineLength = 1
                ScriptName = ''
                Line = 'free -h'
                ScriptLineNumber = 1
                OffsetInLine = 1
            }
            Test-UnixPSInvocationOutput $invocation | Should Be $true
        }
        It 'formats binary sizes and zero-total percentages' {
            ConvertTo-UnixPSBytes 1073741824 | Should Be '1.0 GiB'
            Format-UnixPSPercent 0 0 | Should Be 'n/a'
        }
        It 'supports ASCII trees and bars' {
            $saved = $script:Config.Appearance.Unicode
            try {
                $script:Config.Appearance.Unicode = $false
                Format-UnixPSTreeName 'part1' $true | Should Be '`-part1'
                Format-UnixPSBar 1 2 4 | Should Be '##--'
            } finally {
                $script:Config.Appearance.Unicode = $saved
            }
        }
        It 'handles narrow tables and numeric alignment' {
            Mock Get-UnixPSWidth {
                20
            }
            $output = @(Write-UnixPSData @([pscustomobject]@{
                Name = 'averylongdevicename'
                Size = 12
            }) @('Name', 'Size') @{

            } @('Size'))
            ($output -join '') | Should Not Match '~'
            @($output | Where-Object Length -gt 20).Count | Should Be 0
            $output.Count | Should BeGreaterThan 2
        }
        It 'serializes an empty result as a JSON array' {
            ((Write-UnixPSData @() @() @{
                json = $true
            }) -replace '\s', '') | Should Be '[]'
        }
        It 'stacks fields when a table cannot fit' {
            Mock Get-UnixPSWidth {
                20
            }
            $output = @(Write-UnixPSData @([pscustomobject]@{
                Name = 'device'
                Size = 123
                Type = 'disk'
            }) @('Name', 'Size', 'Type') @{

            })
            $output[0] | Should Be 'Name: device'
            @($output | Where-Object Length -gt 20).Count | Should Be 0
        }
        It 'rejects invalid configuration at import' {
            Mock Import-PowerShellDataFile {
                @{
                    Appearance = @{
                        Theme = 'default'
                        Color = 'wrong'
                        Icons = $false
                        Unicode = $true
                        Verbose = $false
                    }
                    Compatibility = @{
                        StrictArguments = $true
                        RespectNoColor = $true
                    }
                }
            }
            $caught = $false
            try {
                Read-UnixPSConfiguration | Out-Null
            } catch {
                $caught = $true
            }
            $caught | Should Be $true
        }
    }

    Describe 'Windows provider transformations' {
        It 'serializes absent optional provider properties as JSON null' {
            $row = [pscustomobject]@{
                Missing = Get-UnixPSProperty ([pscustomobject]@{}) 'Absent'
                Empty = Get-UnixPSProperty ([pscustomobject]@{Value=$null}) 'Value'
            }
            $json = $row | ConvertTo-Json
            $json | Should Match '"Missing":\s*null'
            $json | Should Match '"Empty":\s*null'
        }
        Mock Get-UnixPSCim {
            param($Class)
            switch ($Class) {
                Win32_OperatingSystem {
                    [pscustomobject]@{
                        TotalVisibleMemorySize = 8192
                        FreePhysicalMemory = 2048
                    }
                }
                Win32_PageFileUsage {
                    [pscustomobject]@{
                        AllocatedBaseSize = 16
                        CurrentUsage = 4
                    }
                }
                Win32_Processor {
                    [pscustomobject]@{
                        Architecture = 9
                        DeviceID = 'CPU0'
                        Manufacturer = 'GenuineIntel'
                        Name = 'Fixture CPU'
                        NumberOfCores = 4
                        NumberOfLogicalProcessors = 8
                        MaxClockSpeed = 3500
                    }
                }
            }
        }
        It 'uses Windows physical memory and actual pagefile allocation' {
            $data = free -h --json | ConvertFrom-Json
            $data[0].Total | Should Be 8388608
            $data[0].Used | Should Be 6291456
            $data[1].Total | Should Be 16777216
            $data[1].Used | Should Be 4194304
        }
        It 'supports human and byte output plus extended bars' {
            (free -h --verbose --plain | Out-String) | Should Match '8.0 MiB'
            (free -b | Out-String) | Should Match '8388608'
        }
        It 'rejects contradictory units and unused operands' {
            free -hb 2>$null
            $LASTEXITCODE | Should Be 2
            lscpu unexpected 2>$null
            $LASTEXITCODE | Should Be 2
        }
        It 'keeps per-socket processor topology' {
            $data = lscpu --json | ConvertFrom-Json
            $data[0].LogicalProcessors | Should Be 8
            $data[0].Cores | Should Be 4
            $data[0].Architecture | Should Be 'x86_64'
        }
        It 'reports provider errors without invented output' {
            Mock Get-UnixPSCim {
                throw 'provider denied'
            }
            @(free --json 2>$null).Count | Should Be 0
            $LASTEXITCODE | Should Be 2
        }
    }

    Describe 'Storage and PnP transformations' {
        It 'retains disks and partitions when optional volume discovery fails' {
            Mock Get-Volume { throw 'fixture optional volume unavailable' }
            $data = lsblk --json | ConvertFrom-Json
            $LASTEXITCODE | Should Be 0
            $data.Count | Should Be 2
            $data[1].Type | Should Be 'partition'
            $data[1].FileSystem | Should BeNullOrEmpty
        }
        BeforeEach {
            Mock Get-UnixPSCim {
                @()
            }
            Mock Get-UnixPSDeviceProperties {
                @{

                }
            }
            Mock Get-Disk {
                [pscustomobject]@{
                    Number = 0
                    Path = 'WindowsDiskPath0'
                    Size = 1GB
                    FriendlyName = 'Fixture disk'
                }
            }
            Mock Get-Partition {
                New-CimInstance -Namespace 'root/Microsoft/Windows/Storage' -ClassName MSFT_Partition -ClientOnly -Property @{
                    DiskId = 'WindowsDiskId0'
                    PartitionNumber = [uint32]1
                    Size = [uint64]512MB
                    AccessPaths = [string[]]@('Z:\')
                }
            }
            Mock Get-Volume {
                [pscustomobject]@{
                    FileSystemType = 'NTFS'
                }
            }
            Mock Get-PnpDevice {
                @([pscustomobject]@{
                    InstanceId = 'USB\VID_1234&PID_ABCD\fixture'
                    FriendlyName = 'USB fixture'
                    Class = 'USB'
                    Status = 'OK'
                }, [pscustomobject]@{
                    InstanceId = 'PCI\VEN_1234&DEV_ABCD\fixture'
                    FriendlyName = 'PCI fixture'
                    Class = 'System'
                    Status = 'OK'
                })
            }
        }
        It 'associates partitions with Windows disks and volumes' {
            $rows = lsblk -f --json | ConvertFrom-Json
            $rows.Count | Should Be 2
            $rows[1].Parent | Should Be 'WindowsDiskPath0'
            $rows[1].FileSystem | Should Be 'NTFS'
            $rows[1].Mountpoint | Should Be 'Z:\'
            $rows[1].Size | Should Be 536870912
        }
        It 'supports combined filesystem and byte arguments' {
            (lsblk -fb --plain | Out-String) | Should Match '536870912'
        }
        It 'selects present USB and PCI enumerator records' {
            $usb = lsusb --json | ConvertFrom-Json
            $pci = lspci --json | ConvertFrom-Json
            $usb[0].Name | Should Be 'USB fixture'
            $pci[0].Name | Should Be 'PCI fixture'
        }
        It 'reads EFI filesystems from a matching unmounted Windows volume without inference' {
            $guidPath = '\\?\Volume{fixture}\'
            Mock Get-Partition {
                New-CimInstance -Namespace 'root/Microsoft/Windows/Storage' -ClassName MSFT_Partition -ClientOnly -Property @{
                    DiskId = 'WindowsDiskId0'
                    PartitionNumber = [uint32]1
                    Size = [uint64]512MB
                    AccessPaths = [string[]]@('\\?\Volume{fixture}\')
                }
            }
            Mock Get-Volume {
                @()
            }
            Mock Get-UnixPSCim {
                [pscustomobject]@{
                    DeviceID = '\\?\Volume{fixture}\'
                    FileSystem = 'FAT32'
                    Label = 'ESP'
                }
            }
            $rows = lsblk -f --json | ConvertFrom-Json
            $rows[1].FileSystem | Should Be 'FAT32'
            $rows[1].Mountpoint | Should BeNullOrEmpty
            $rows[1].AccessPaths[0] | Should Be $guidPath
        }
        It 'does not assume an EFI filesystem if Windows volume metadata is missing' {
            Mock Get-Volume {
                @()
            }
            $rows = lsblk --json | ConvertFrom-Json
            $rows[1].FileSystem | Should BeNullOrEmpty
        }
        It 'validates upstream-style storage column names' {
            (lsblk -o 'NAME,FSTYPE,MOUNTPOINTS' --plain | Out-String) | Should Match 'FSTYPE'
            lsblk -o UUID 2>$null
            $LASTEXITCODE | Should Be 2
        }
        It 'parses USB IDs and groups only interfaces with verified present parents' {
            Mock Get-PnpDevice {
                @([pscustomobject]@{
                    InstanceId = 'USB\VID_1234&PID_ABCD\physical'
                    FriendlyName = 'Physical'
                    Class = 'USB'
                    Status = 'OK'
                }, [pscustomobject]@{
                    InstanceId = 'USB\VID_1234&PID_ABCD&MI_00\interface'
                    FriendlyName = 'Interface'
                    Class = 'HID'
                    Status = 'OK'
                })
            }
            Mock Get-UnixPSDeviceProperties {
                @{
                    'USB\VID_1234&PID_ABCD&MI_00\interface' = @{
                        'DEVPKEY_Device_Parent' = 'USB\VID_1234&PID_ABCD\physical'
                    }
                }
            }
            $rows = lsusb --json | ConvertFrom-Json
            $rows.Count | Should Be 2
            $rows[0].Id | Should Be '1234:abcd'
            (lsusb --plain | Out-String) | Should Not Match 'Interface'
            (lsusb --all --plain | Out-String) | Should Match 'Interface'
        }
        It 'decodes PCI BDF only from valid Windows bus and address properties' {
            Mock Get-UnixPSDeviceProperties {
                @{
                    'PCI\VEN_1234&DEV_ABCD\fixture' = @{
                        'DEVPKEY_Device_BusNumber' = 4
                        'DEVPKEY_Device_Address' = 131075
                        'DEVPKEY_Device_LocationInfo' = 'reported Windows location'
                    }
                }
            }
            $rows = lspci --json | ConvertFrom-Json
            $rows[0].Id | Should Be '1234:abcd'
            $rows[0].Address | Should Be '04:02.3'
            $rows[0].Segment | Should BeNullOrEmpty
        }
        It 'keeps PCI addresses unknown when optional properties are absent' {
            $rows = lspci --json | ConvertFrom-Json
            $rows[0].Address | Should BeNullOrEmpty
        }
        It 'sorts PCI by numeric BDF with unknown addresses last and stable IDs for ties' {
            Mock Get-PnpDevice {
                @('a', 'b', 'c', 'd', 'e', 'f', 'g' | ForEach-Object {
                    [pscustomobject]@{
                        InstanceId = "PCI\VEN_1234&DEV_ABCD\$_"
                        FriendlyName = $_
                        Class = 'System'
                        Status = 'OK'
                    }
                })
            }
            Mock Get-UnixPSDeviceProperties {
                @{
                    'PCI\VEN_1234&DEV_ABCD\a' = @{
                        'DEVPKEY_Device_BusNumber' = 16
                        'DEVPKEY_Device_Address' = 0
                    }
                    'PCI\VEN_1234&DEV_ABCD\b' = @{
                        'DEVPKEY_Device_BusNumber' = 2
                        'DEVPKEY_Device_Address' = 131075
                    }
                    'PCI\VEN_1234&DEV_ABCD\c' = @{
                        'DEVPKEY_Device_BusNumber' = 2
                        'DEVPKEY_Device_Address' = 131073
                    }
                    'PCI\VEN_1234&DEV_ABCD\d' = @{
                        'DEVPKEY_Device_BusNumber' = 2
                        'DEVPKEY_Device_Address' = 65536
                    }
                    'PCI\VEN_1234&DEV_ABCD\f' = @{
                        'DEVPKEY_Device_BusNumber' = 2
                        'DEVPKEY_Device_Address' = 131073
                    }
                    'PCI\VEN_1234&DEV_ABCD\g' = @{
                        'DEVPKEY_Device_BusNumber' = 2
                        'DEVPKEY_Device_Address' = -1
                    }
                }
            }
            $rows = lspci --json | ConvertFrom-Json
            ($rows.Name -join ',') | Should Be 'd,c,f,b,a,e,g'
            $rows[-1].Address | Should BeNullOrEmpty
            $text = lspci --plain | Out-String
            ($text.IndexOf('02:01.0') -lt $text.IndexOf('10:00.0')) | Should Be $true
        }
    }

    Describe 'Color spelling command equivalence' {
        BeforeEach {
            Mock Get-UnixPSCim {
                param($Class)
                switch ($Class) {
                    Win32_OperatingSystem {
                        [pscustomobject]@{
                            TotalVisibleMemorySize = 8192
                            FreePhysicalMemory = 2048
                        }
                    }
                    Win32_PageFileUsage {
                        [pscustomobject]@{
                            AllocatedBaseSize = 16
                            CurrentUsage = 4
                        }
                    }
                    Win32_Processor {
                        [pscustomobject]@{
                            Architecture = 9
                            DeviceID = 'CPU0'
                            Manufacturer = 'GenuineIntel'
                            Name = 'Fixture CPU'
                            NumberOfCores = 4
                            NumberOfLogicalProcessors = 8
                            MaxClockSpeed = 3500
                        }
                    }
                    Win32_Volume {
                        @()
                    }
                }
            }
            Mock Get-Disk {
                [pscustomobject]@{
                    Number = 0
                    Path = 'WindowsDiskPath0'
                    Size = 1GB
                    FriendlyName = 'Fixture disk'
                }
            }
            Mock Get-Partition {
                New-CimInstance -Namespace 'root/Microsoft/Windows/Storage' -ClassName MSFT_Partition -ClientOnly -Property @{
                    DiskId = 'WindowsDiskId0'
                    PartitionNumber = [uint32]1
                    Size = [uint64]512MB
                    AccessPaths = [string[]]@('Z:\')
                }
            }
            Mock Get-Volume {
                [pscustomobject]@{
                    FileSystemType = 'NTFS'
                }
            }
            Mock Get-UnixPSDeviceProperties {
                @{

                }
            }
            Mock Get-PnpDevice {
                @([pscustomobject]@{
                    InstanceId = 'USB\VID_1234&PID_ABCD\fixture'
                    FriendlyName = 'USB fixture'
                    Class = 'USB'
                    Status = 'OK'
                }, [pscustomobject]@{
                    InstanceId = 'PCI\VEN_1234&DEV_ABCD\fixture'
                    FriendlyName = 'PCI fixture'
                    Class = 'System'
                    Status = 'OK'
                })
            }
            Mock Get-Process {
                [pscustomobject]@{
                    Id = 123
                    ProcessName = 'fixture'
                }
            }
        }
        foreach ($mode in @('auto', 'always', 'never')) {
            It "produces identical $mode output and status for every color-capable UnixPS command" {
                foreach ($name in @('which', 'type', 'free', 'lscpu', 'lsblk', 'lsusb', 'lspci', 'pgrep')) {
                    [object[]]$operands = @(switch ($name) {
                        which {
                            'powershell'
                        }
                        type {
                            'type'
                        }
                        pgrep {
                            'fixture'
                        }

                    })
                    $canonical = @(& "UnixPS\$name" "--color=$mode" @operands) -join "`n"
                    $status = $global:LASTEXITCODE
                    $status | Should Be 0
                    $alias = @(& "UnixPS\$name" '--colour' $mode @operands) -join "`n"
                    $alias | Should Be $canonical
                    $global:LASTEXITCODE | Should Be $status
                    $alias.Contains([string][char]27) | Should Be ($mode -eq 'always')
                }
            }
        }
        It 'preserves JSON and plain precedence for both spellings' {
            foreach ($option in @('--plain', '--json')) {
                $canonical = @(free --color=always $option) -join "`n"
                $alias = @(free --colour=always $option) -join "`n"
                $alias | Should Be $canonical
                $alias.Contains([string][char]27) | Should Be $false
            }
        }
        It 'does not introduce color options on commands that do not support them' {
            foreach ($name in @('export', 'unset', 'watch')) {
                & "UnixPS\$name" --color=never --help 2>$null
                $status = $global:LASTEXITCODE
                & "UnixPS\$name" --colour=never --help 2>$null
                $global:LASTEXITCODE | Should Be $status
                $global:LASTEXITCODE | Should Be 2
            }
        }
    }

    Describe 'Process criteria fixtures' {
        Mock Get-Process {
            @([pscustomobject]@{
                Id = 101
                ProcessName = 'Fixture'
            }, [pscustomobject]@{
                Id = 102
                ProcessName = 'fixture-long'
            }, [pscustomobject]@{
                Id = $PID
                ProcessName = 'Fixture'
            })
        }
        It 'combines case-insensitive and exact-name criteria and excludes itself' {
            $rows = pgrep -ilx --json fixture | ConvertFrom-Json
            @($rows).Count | Should Be 1
            $rows[0].Id | Should Be 101
        }
        It 'inverts selection while preserving the count meaning' {
            pgrep -vc '^Fixture$' | Should Be 1
            $LASTEXITCODE | Should Be 0
        }
        It 'does not invent inaccessible command lines for inverse full matching' {
            Mock Get-UnixPSCim {
                @([pscustomobject]@{
                    ProcessId = 101
                    Name = 'fixture.exe'
                    CommandLine = 'fixture --target'
                }, [pscustomobject]@{
                    ProcessId = 102
                    Name = 'hidden.exe'
                    CommandLine = $null
                })
            }
            $rows = pgrep -fv --json no-match | ConvertFrom-Json
            @($rows).Count | Should Be 1
            $rows[0].Id | Should Be 101
        }
    }
}

Describe 'Process selection and finite watch' {
    It 'returns zero count and status 1 for no processes' {
        UnixPS\pgrep -c '^UNIXPS_MISSING_949779$' | Should Be 0
        $LASTEXITCODE | Should Be 1
    }
    It 'rejects malformed regex and unsupported flags' {
        UnixPS\pgrep '[' 2>$null
        $LASTEXITCODE | Should Be 2
        UnixPS\pgrep -u root name 2>$null
        $LASTEXITCODE | Should Be 2
    }
    It 'captures exactly two noninteractive snapshots' {
        $out = @(UnixPS\watch -n 0.1 --count 2 {
            'snapshot'
        })
        $out.Count | Should Be 2
        $out[0] | Should Be 'snapshot'
    }
    It 'passes child arguments without shell evaluation' {
        (UnixPS\watch --count 1 {
            param($value) $value
        } 'literal;not-a-command') | Should Be 'literal;not-a-command'
    }
    It 'rejects invalid refresh intervals' {
        UnixPS\watch -n NaN --count 1 {
            'bad'
        } 2>$null
        $LASTEXITCODE | Should Be 2
        UnixPS\watch -n0 --count 1 {
            'bad'
        } 2>$null
        $LASTEXITCODE | Should Be 2
    }
    It 'selects process names with combined flags and excludes the host' {
        $pattern = ([Diagnostics.Process]::GetCurrentProcess()).ProcessName
        $result = UnixPS\pgrep -ilx --json $pattern | ConvertFrom-Json
        @($result | Where-Object Id -eq $PID).Count | Should Be 0
    }
    It 'retains plain text through a PowerShell pipeline and redirection' {
        $output = UnixPS\which powershell | ForEach-Object {
            $_
        }
        $output.Contains([string][char]27) | Should Be $false
        $path = Join-Path $root ('tests/.tmp-'+[guid]::NewGuid().ToString('N'))
        try {
            UnixPS\which powershell > $path
            (Get-Content -LiteralPath $path) | Should Match 'powershell.exe$'
        } finally {
            if (Test-Path -LiteralPath $path) {
                Remove-Item -LiteralPath $path
            }
        }
    }
    It 'preserves the installed Coreutils text pipeline' {
        $core = 'C:\Program Files\coreutils\coreutils.exe'
        if (-not (Test-Path -LiteralPath $core)) {
            Set-TestInconclusive 'Local Coreutils installation absent'
            return
        }
        $before = & $core printf 'unixps\n' | & $core wc -l
        Remove-Module UnixPS
        Import-Module $manifest -DisableNameChecking -NoClobber -ArgumentList Native
        $after = & $core printf 'unixps\n' | & $core wc -l
        $after.Trim() | Should Be '1'
        $after | Should Be $before
    }
}

Describe 'Isolated current-user profile lifecycle' {
    BeforeEach {
        $fixture = Join-Path $root ('tests/.tmp-'+[guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $fixture
        $profileFile = Join-Path $fixture 'profile.ps1'
    }
    AfterEach {
        $resolved = [IO.Path]::GetFullPath($fixture)
        $testRoot = [IO.Path]::GetFullPath((Join-Path $root 'tests'))+'\'
        if (-not $resolved.StartsWith($testRoot, [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Unsafe fixture cleanup path'
        }
        Remove-Item -LiteralPath $resolved -Recurse -Force
    }
    It 'restores original UTF-8 bytes and is idempotent' {
        $bytes = [Text.UTF8Encoding]::new($false).GetBytes("# prompt`n'preserved'")
        [IO.File]::WriteAllBytes($profileFile, $bytes)
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile
        $once = [IO.File]::ReadAllBytes($profileFile)
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($profileFile)) | Should Be ([Convert]::ToBase64String($once))
        & (Join-Path $root 'uninstall.ps1') -ProfilePath $profileFile
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($profileFile)) | Should Be ([Convert]::ToBase64String($bytes))
        & (Join-Path $root 'uninstall.ps1') -ProfilePath $profileFile
    }
    It 'preserves UTF-16 and unrelated edits made after installation' {
        $encoding = [Text.UnicodeEncoding]::new($false, $true)
        $original = [byte[]]($encoding.GetPreamble()+$encoding.GetBytes('# existing'))
        [IO.File]::WriteAllBytes($profileFile, $original)
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile
        $addition = $encoding.GetBytes("`r`n# later edit")
        [IO.File]::WriteAllBytes($profileFile, [byte[]]([IO.File]::ReadAllBytes($profileFile)+$addition))
        & (Join-Path $root 'uninstall.ps1') -ProfilePath $profileFile
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($profileFile)) | Should Be ([Convert]::ToBase64String([byte[]]($original+$addition)))
    }
    It 'removes a newly created profile only when otherwise empty' {
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile
        & (Join-Path $root 'uninstall.ps1') -ProfilePath $profileFile
        Test-Path -LiteralPath $profileFile | Should Be $false
    }
    It 'supports a preview with no writes' {
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile -WhatIf
        Test-Path -LiteralPath $profileFile | Should Be $false
        Test-Path -LiteralPath ($profileFile+'.unixps.json') | Should Be $false
    }
    It 'refuses an unrecognized recorded state version without changing bytes' {
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile
        $before = [Convert]::ToBase64String([IO.File]::ReadAllBytes($profileFile))
        $recordPath = $profileFile+'.unixps.json'
        $record = [IO.File]::ReadAllText($recordPath) | ConvertFrom-Json
        $record.Version = 99
        [IO.File]::WriteAllText($recordPath, ($record | ConvertTo-Json))
        $stateBefore = [IO.File]::ReadAllText($recordPath)
        $caught = $false
        try { & (Join-Path $root 'install.ps1') -ProfilePath $profileFile } catch { $caught = $true }
        $caught | Should Be $true
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($profileFile)) | Should Be $before
        [IO.File]::ReadAllText($recordPath) | Should Be $stateBefore
    }
    It 'refuses an empty recorded import block without changing bytes' {
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile
        $before = [Convert]::ToBase64String([IO.File]::ReadAllBytes($profileFile))
        $recordPath = $profileFile+'.unixps.json'
        $record = [IO.File]::ReadAllText($recordPath) | ConvertFrom-Json
        $record.Block = ''
        [IO.File]::WriteAllText($recordPath, ($record | ConvertTo-Json))
        $stateBefore = [IO.File]::ReadAllText($recordPath)
        $caught = $false
        try { & (Join-Path $root 'install.ps1') -ProfilePath $profileFile } catch { $caught = $true }
        $caught | Should Be $true
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($profileFile)) | Should Be $before
        [IO.File]::ReadAllText($recordPath) | Should Be $stateBefore
    }
    It 'refuses to remove an edited import block' {
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile
        $text = [IO.File]::ReadAllText($profileFile).Replace('-NoClobber', '-Force')
        [IO.File]::WriteAllText($profileFile, $text)
        $caught = $false
        try {
            & (Join-Path $root 'uninstall.ps1') -ProfilePath $profileFile | Out-Null
        } catch {
            $caught = $true
        }
        $caught | Should Be $true
        Test-Path -LiteralPath ($profileFile+'.unixps.json') | Should Be $true
    }
    It 'preserves a UTF-8 BOM through installation and removal' {
        $encoding = [Text.UTF8Encoding]::new($true)
        $bytes = [byte[]]($encoding.GetPreamble()+$encoding.GetBytes('# BOM profile'))
        [IO.File]::WriteAllBytes($profileFile, $bytes)
        & (Join-Path $root 'install.ps1') -ProfilePath $profileFile
        & (Join-Path $root 'uninstall.ps1') -ProfilePath $profileFile
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($profileFile)) | Should Be ([Convert]::ToBase64String($bytes))
    }
}
