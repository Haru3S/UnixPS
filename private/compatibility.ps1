# SPDX-License-Identifier: GPL-3.0-or-later
function Invoke-UnixPSCommand {
    param($Name, [scriptblock]$Body, $Invocation)
    $global:LASTEXITCODE = 0
    $UnixPSOutputIsTerminal=Test-UnixPSOutputContext $Invocation
    try { & $Body } catch {
        if ($global:LASTEXITCODE -eq 0) { $global:LASTEXITCODE = 2 }
        Write-Error -Message "${Name}: $($_.Exception.Message)" -ErrorId "UnixPS.$Name" -Category InvalidOperation
    }
}
function Get-UnixPSCim($Class, $Filter) {
    $params = @{ ClassName=$Class; ErrorAction='Stop' }
    if ($Filter) { $params.Filter=$Filter }
    try { Get-CimInstance @params } catch { throw "Windows provider $Class unavailable: $($_.Exception.Message)" }
}
function Get-UnixPSProperty($Object, $Name) {
    if ($null -ne $Object -and $Object.PSObject.Properties[$Name]) { $Object.PSObject.Properties[$Name].Value }
}

function Find-UnixPSCoreutils {
    # PATH first, then registered install locations. A generic ls.exe is not sufficient.
    $directories = [System.Collections.Generic.List[string]]::new()
    foreach ($command in @(Get-Command ls.exe -CommandType Application -All -ErrorAction SilentlyContinue)) {
        $directories.Add([IO.Path]::GetDirectoryName($command.Source))
    }
    foreach ($root in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')) {
        foreach ($key in @(Get-ChildItem -LiteralPath $root -ErrorAction SilentlyContinue)) {
            $entry=Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
            if ($entry -and $entry.PSObject.Properties['DisplayName'] -and $entry.DisplayName -like 'Coreutils for Windows*' -and $entry.PSObject.Properties['InstallLocation'] -and $entry.InstallLocation) {
                $directories.Add((Join-Path $entry.InstallLocation 'bin'))
            }
        }
    }
    foreach ($directory in @($directories | Select-Object -Unique)) {
        $probe=Join-Path $directory 'ls.exe'
        if (-not (Test-Path -LiteralPath $probe -PathType Leaf)) { continue }
        $version=(Get-Item -LiteralPath $probe).VersionInfo
        if ($version.ProductName -ne 'coreutils') { continue }
        # Only adopt executables identified as Coreutils; never private Git binaries.
        return @(Get-ChildItem -LiteralPath $directory -Filter '*.exe' -File | Where-Object { $_.VersionInfo.ProductName -eq 'coreutils' })
    }
    @()
}

function Set-UnixPSCommandAlias($Name, $Target) {
    $function=& $script:AliasBridge 'Function' @{Name=$Name}
    if ($function) { $script:CompatibilityState.Functions+=@([pscustomobject]@{Name=$Name;Definition=$function.Definition}) }
    $prior=Get-Alias -Name $Name -Scope Global -ErrorAction SilentlyContinue
    if ($prior -and ($prior.Options -band [System.Management.Automation.ScopedItemOptions]::Constant)) {
        Write-Warning "UnixPS: protected alias '$Name' was preserved. Use the executable path or UnixPS-qualified command."
        return
    }
    $options=if ($prior) { $prior.Options } else { [System.Management.Automation.ScopedItemOptions]::None }
    $description='UnixPS '+$script:CompatibilityState.Owner
    $original=if ($prior) { [pscustomobject]@{ Definition=$prior.Definition; Description=$prior.Description; Options=$prior.Options; Module=$prior.Module } } else { $null }
    $record=[pscustomobject]@{ Name=$Name; Original=$original; Target=$Target; Options=$options; Description=$description }
    $parameters=@{Name=$Name;Value=$Target;Description=$description;Option=$options;Scope='Global';Force=$true;ErrorAction='Stop'}
    & $script:AliasBridge 'Set' $parameters
    $script:CompatibilityState.Aliases.Add($record)
}

function Initialize-UnixPSCompatibility {
    $script:CompatibilityState=@{ Owner=[guid]::NewGuid().ToString('N'); Aliases=[System.Collections.Generic.List[object]]::new(); Coreutils=@(); Functions=@(); NativeColor=@{} }
    if ($script:Config.Compatibility.CommandMode -eq 'Native') { return }
    try {
        $script:CompatibilityState.Coreutils=@(Find-UnixPSCoreutils)
        foreach ($command in $script:CompatibilityState.Coreutils) {
            $target=$command.FullName
            if ($command.BaseName -in @('ls','dir','vdir','grep')) {
                $target=New-UnixPSNativeColorLauncher $command.BaseName $command.FullName
                $script:CompatibilityState.NativeColor[$command.BaseName]=[pscustomobject]@{Target=$command.FullName;Launcher=$target}
            }
            Set-UnixPSCommandAlias $command.BaseName $target
        }
        # An alias to a module-qualified function remains usable with -NoClobber imports.
        foreach ($name in @('which','type','export','unset','free','lscpu','lsblk','lsusb','lspci','pgrep','watch')) {
            Set-UnixPSCommandAlias $name "UnixPS\$name"
        }
        if (-not $script:CompatibilityState.Coreutils.Count) { Write-Warning 'UnixPS: no registered or PATH-discovered Coreutils executables found; native PowerShell commands remain available.' }
    } catch { Restore-UnixPSCompatibility; throw }
}

function Restore-UnixPSCompatibility {
    foreach ($record in $script:CompatibilityState.Aliases) {
        $current=Get-Alias -Name $record.Name -Scope Global -ErrorAction SilentlyContinue
        # Preserve a user's later edits/removal; restore only aliases still owned by this load.
        if (-not $current -or $current.Definition -ne $record.Target -or $current.Description -ne $record.Description -or $current.Options -ne $record.Options) { continue }
        if ($record.Original) {
            $parameters=@{Name=$record.Name;Value=$record.Original.Definition;Description=$record.Original.Description;Option=$record.Original.Options;Scope='Global';Force=$true}
            if ($record.Original.Module) {
                if (@(Get-Module -All | Where-Object { $_ -eq $record.Original.Module }).Count) {
                    & $record.Original.Module { param($parameters) Set-Alias @parameters } $parameters
                } else { & $script:AliasBridge 'Remove' @{Name=$record.Name} }
            } else { & $script:AliasBridge 'Set' $parameters }
        } else {
            & $script:AliasBridge 'Remove' @{Name=$record.Name}
        }
    }
}
