# SPDX-License-Identifier: GPL-3.0-or-later
function Invoke-UnixPSCommand {
    param($Name, [scriptblock]$Body, $Invocation)
    $global:LASTEXITCODE = 0
    $UnixPSOutputIsTerminal = Test-UnixPSOutputContext $Invocation
    try {
        & $Body
    } catch {
        if ($global:LASTEXITCODE -eq 0) {
            $global:LASTEXITCODE = 2
        }
        Write-Error -Message "${Name}: $($_.Exception.Message)" -ErrorId "UnixPS.$Name" -Category InvalidOperation
    }
}
function Get-UnixPSCim($Class, $Filter) {
    $params = @{
        ClassName = $Class
        ErrorAction = 'Stop'
    }
    if ($Filter) {
        $params.Filter = $Filter
    }
    try {
        Get-CimInstance @params
    } catch {
        throw "Windows provider $Class unavailable: $($_.Exception.Message)"
    }
}
function Get-UnixPSProperty($Object, $Name) {
    if ($null -ne $Object -and $Object.PSObject.Properties[$Name]) {
        return $Object.PSObject.Properties[$Name].Value
    }
    # No success-stream output becomes AutomationNull inside some expressions,
    # which ConvertTo-Json represents as {}. Missing metadata must stay JSON null.
    $null
}

function Find-UnixPSCoreutils {
    # PATH first, then registered install locations. A generic ls.exe is not sufficient.
    $directories = [System.Collections.Generic.List[string]]::new()
    foreach ($command in @(Get-Command ls.exe -CommandType Application -All -ErrorAction SilentlyContinue)) {
        $directories.Add([IO.Path]::GetDirectoryName($command.Source))
    }
    # Validate PATH before reading installation registration. RegistryKey avoids a
    # provider pipeline and property-object allocation for every installed program.
    foreach ($directory in @($directories | Select-Object -Unique)) {
        $probe = Join-Path $directory 'ls.exe'
        if ([IO.File]::Exists($probe) -and [Diagnostics.FileVersionInfo]::GetVersionInfo($probe).ProductName -eq 'coreutils') {
            return @(Get-ChildItem -LiteralPath $directory -Filter '*.exe' -File | Where-Object {
                $_.VersionInfo.ProductName -eq 'coreutils'
            })
        }
    }
    $directories.Clear()
    foreach ($hive in @([Microsoft.Win32.Registry]::CurrentUser, [Microsoft.Win32.Registry]::LocalMachine)) {
        foreach ($location in @('Software\Microsoft\Windows\CurrentVersion\Uninstall', 'Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')) {
            $registry = $null
            try {
                $registry = $hive.OpenSubKey($location)
                if (-not $registry) {
                    continue
                }
                foreach ($name in $registry.GetSubKeyNames()) {
                    $entry = $null
                    try {
                        $entry = $registry.OpenSubKey($name)
                        if ($entry -and $entry.GetValue('DisplayName', '') -like 'Coreutils for Windows*') {
                            $install = [string]$entry.GetValue('InstallLocation', '')
                            if ($install) {
                                $directories.Add((Join-Path $install 'bin'))
                            }
                        }
                    } finally {
                        if ($entry) {
                            $entry.Dispose()
                        }
                    }
                }
            } catch [System.Security.SecurityException] {
                Write-Verbose "Coreutils registration inaccessible: $location"
            }
            finally {
                if ($registry) {
                    $registry.Dispose()
                }
            }
        }
    }
    foreach ($directory in @($directories | Select-Object -Unique)) {
        $probe = Join-Path $directory 'ls.exe'
        if (-not (Test-Path -LiteralPath $probe -PathType Leaf)) {
            continue
        }
        $version = (Get-Item -LiteralPath $probe).VersionInfo
        if ($version.ProductName -ne 'coreutils') {
            continue
        }
        # Only adopt executables identified as Coreutils; never private Git binaries.
        return @(Get-ChildItem -LiteralPath $directory -Filter '*.exe' -File | Where-Object {
            $_.VersionInfo.ProductName -eq 'coreutils'
        })
    }
    @()
}

function Set-UnixPSCommandAlias($Name, $Target) {
    $function = $script:CompatibilityState.CallerFunctions[$Name]
    if ($function) {
        $script:CompatibilityState.Functions += @([pscustomobject]@{
            Name = $Name
            Definition = $function.Definition
        })
    }
    $prior = $script:CompatibilityState.CallerAliases[$Name]
    if ($prior -and ($prior.Options -band [System.Management.Automation.ScopedItemOptions]::Constant)) {
        Write-Warning "UnixPS: protected alias '$Name' was preserved. Use the executable path or UnixPS-qualified command."
        return
    }
    $options = if ($prior) {
        $prior.Options
    } else {
        [System.Management.Automation.ScopedItemOptions]::None
    }
    $description = 'UnixPS '+$script:CompatibilityState.Owner
    $original = if ($prior) {
        [pscustomobject]@{
            Definition = $prior.Definition
            Description = $prior.Description
            Options = $prior.Options
            Module = $prior.Module
        }
    } else {
        $null
    }
    $record = [pscustomobject]@{
        Name = $Name
        Original = $original
        Target = $Target
        Options = $options
        Description = $description
        Removed = $false
    }
    $parameters = @{
        Name = $Name
        Value = $Target
        Description = $description
        Option = $options
        Scope = 'Global'
        Force = $true
        ErrorAction = 'Stop'
    }
    & $script:AliasBridge 'Set' $parameters
    $script:CompatibilityState.Aliases.Add($record)
}

function Set-UnixPSFunctionPrecedence($Name) {
    $function = $script:CompatibilityState.CallerFunctions[$Name]
    $prior = $script:CompatibilityState.CallerAliases[$Name]
    if ($function -or ($prior -and ($prior.Options -band [System.Management.Automation.ScopedItemOptions]::Constant))) {
        Set-UnixPSCommandAlias $Name "UnixPS\$Name"
        return
    }
    if ($prior) {
        if ($PSVersionTable.PSVersion.Major -le 5 -and ($prior.Options -band [System.Management.Automation.ScopedItemOptions]::AllScope)) {
            Set-UnixPSCommandAlias $Name "UnixPS\$Name"
            return
        }
        $original = [pscustomobject]@{
            Definition = $prior.Definition
            Description = $prior.Description
            Options = $prior.Options
            Module = $prior.Module
        }
        $record = [pscustomobject]@{
            Name = $Name
            Original = $original
            Target = $null
            Options = $prior.Options
            Description = ''
            Removed = $true
        }
        & $script:AliasBridge 'Remove' @{
            Name = $Name
        }
        $script:CompatibilityState.Aliases.Add($record)
    }
    # With no colliding caller function/alias, Import-Module can import the real
    # exported function, preserving ModuleName and conventional Get-Command output.
}

function Initialize-UnixPSCompatibility {
    $script:CompatibilityState = @{
        Owner = [guid]::NewGuid().ToString('N')
        Aliases = [System.Collections.Generic.List[object]]::new()
        Coreutils = @()
        Functions = @()
        NativeColor = @{

        }
        CallerFunctions = @{

        }
        CallerAliases = @{

        }
    }
    if ($script:Config.Compatibility.CommandMode -eq 'Native') {
        return
    }
    try {
        foreach ($function in (& $script:AliasBridge 'Functions' @{

        })) {
            $script:CompatibilityState.CallerFunctions[$function.Name] = $function
        }
        foreach ($alias in (Get-Alias -Scope Global)) {
            $script:CompatibilityState.CallerAliases[$alias.Name] = $alias
        }
        $discoveryClock = [Diagnostics.Stopwatch]::StartNew()
        $script:CompatibilityState.Coreutils = @(Find-UnixPSCoreutils)
        $script:StartupTimings.NativeDiscoveryMs = $discoveryClock.Elapsed.TotalMilliseconds
        $script:StartupTimings.NativeLaunchersMs = 0.0
        $script:StartupTimings.AliasRegistrationMs = 0.0
        foreach ($command in $script:CompatibilityState.Coreutils) {
            $target = $command.FullName
            if ($command.BaseName -in @('ls', 'dir', 'vdir', 'grep')) {
                $discoveryClock.Restart()
                $target = New-UnixPSNativeColorLauncher $command.BaseName $command.FullName
                $script:StartupTimings.NativeLaunchersMs += $discoveryClock.Elapsed.TotalMilliseconds
                $script:CompatibilityState.NativeColor[$command.BaseName] = [pscustomobject]@{
                    Target = $command.FullName
                    Launcher = $target
                }
            }
            $discoveryClock.Restart()
            Set-UnixPSCommandAlias $command.BaseName $target
            $script:StartupTimings.AliasRegistrationMs += $discoveryClock.Elapsed.TotalMilliseconds
        }
        # An alias to a module-qualified function remains usable with -NoClobber imports.
        foreach ($name in @('which', 'type', 'export', 'unset', 'free', 'lscpu', 'lsblk', 'lsusb', 'lspci', 'pgrep', 'watch', 'sysinfo')) {
            Set-UnixPSFunctionPrecedence $name
        }
        if (-not $script:CompatibilityState.Coreutils.Count) {
            Write-Warning 'UnixPS: no registered or PATH-discovered Coreutils executables found; native PowerShell commands remain available.'
        }
        $script:CompatibilityState.CallerFunctions.Clear()
        $script:CompatibilityState.CallerAliases.Clear()
    } catch {
        Restore-UnixPSCompatibility
        throw
    }
}

function Restore-UnixPSCompatibility {
    foreach ($record in $script:CompatibilityState.Aliases) {
        $current = Get-Alias -Name $record.Name -Scope Global -ErrorAction SilentlyContinue
        # Preserve a user's later edits/removal; restore only aliases still owned by this load.
        if ($record.Removed) {
            if ($current) {
                continue
            }
        }
        elseif (-not $current -or $current.Definition -ne $record.Target -or $current.Description -ne $record.Description -or $current.Options -ne $record.Options) {
            continue
        }
        if ($record.Original) {
            $parameters = @{
                Name = $record.Name
                Value = $record.Original.Definition
                Description = $record.Original.Description
                Option = $record.Original.Options
                Scope = 'Global'
                Force = $true
            }
            if ($record.Original.Module) {
                if (@(Get-Module -All | Where-Object {
                    $_ -eq $record.Original.Module
                }).Count) {
                    & $record.Original.Module {
                        param($parameters) Set-Alias @parameters
                    } $parameters
                } else {
                    & $script:AliasBridge 'Remove' @{
                        Name = $record.Name
                    }
                }
            } else {
                & $script:AliasBridge 'Set' $parameters
            }
        } else {
            & $script:AliasBridge 'Remove' @{
                Name = $record.Name
            }
        }
    }
}
