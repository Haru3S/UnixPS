# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding(SupportsShouldProcess)]
param([ValidateSet('Install', 'Activate', 'Deactivate', 'Rollback', 'Recover', 'Uninstall')][string]$Action = 'Install',
[string]$Root, [string]$PackagePath, [string]$ProfilePath = $PROFILE.CurrentUserCurrentHost,
[switch]$NoDowngrade)
$ErrorActionPreference = 'Stop'
if (-not $Root) {
    $Root = Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'UnixPS'
}
$Root = [IO.Path]::GetFullPath($Root).TrimEnd('\')
if ($Root -eq [IO.Path]::GetPathRoot($Root).TrimEnd('\')) {
    throw 'An installation root must be a dedicated directory, not a drive root.'
}
if (-not $PackagePath) {
    $PackagePath = Split-Path $PSScriptRoot -Parent
}
$PackagePath = [IO.Path]::GetFullPath($PackagePath).TrimEnd('\')
$statePath = Join-Path $Root 'state.json'
$backup = Join-Path $Root 'state.backup.json'
$activation = Join-Path $Root 'activate.ps1'
function Read-PackageState($Path) {
    $null = Assert-PackagePath $Path $Root
    $value = [IO.File]::ReadAllText($Path) | ConvertFrom-Json
    if ($value.PackageId -ne 'UnixPS' -or $value.CurrentVersion -notmatch '^\d+\.\d+\.\d+$' -or $value.Schema -ne 1) {
        throw 'Invalid UnixPS package state.'
    }
    if (-not (Test-Path -LiteralPath (Join-Path $Root "versions/$($value.CurrentVersion)/UnixPS.psd1") -PathType Leaf)) {
        throw 'Selected UnixPS version is unavailable.'
    }
    $null = Assert-PackagePath (Join-Path $Root "versions/$($value.CurrentVersion)/UnixPS.psd1") $Root
    $value
}
function Write-PackageState($Value, [switch]$PreserveBackup) {
    $next = Join-Path $Root ('state-'+[guid]::NewGuid().ToString('N')+'.tmp')
    [IO.File]::WriteAllText($next, ($Value | ConvertTo-Json -Depth 5), [Text.UTF8Encoding]::new($false))
    try {
        if ([IO.File]::Exists($statePath)) {
            $backupPath = if ($PreserveBackup) {
                Join-Path $Root ('replaced-'+[guid]::NewGuid().ToString('N')+'.tmp')
            } else {
                $backup
            }
            [IO.File]::Replace($next, $statePath, $backupPath)
            if ($PreserveBackup) {
                [IO.File]::Delete($backupPath)
            }
        }
        else {
            [IO.File]::Move($next, $statePath)
        }
    } finally {
        if ([IO.File]::Exists($next)) {
            [IO.File]::Delete($next)
        }
    }
}
function Assert-PackagePath($Path, $Parent) {
    $full = [IO.Path]::GetFullPath($Path)
    if (-not $full.StartsWith($Parent+'\', [StringComparison]::OrdinalIgnoreCase)) {
        throw "Package path escapes its root: $Path"
    }
    if ((Get-Item -LiteralPath $Parent -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
        throw "Linked package parent is unsupported: $Parent"
    }
    $item = Get-Item -LiteralPath $full -Force
    while ($item -and $item.FullName -ne $Parent) {
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw "Linked package path is unsupported: $Path"
        }
        $item = Get-Item -LiteralPath (Split-Path $item.FullName -Parent) -Force
    }
    $full
}
function Open-PackageLock {
    try {
        $path = Join-Path $Root 'package.lock'
        if (Test-Path -LiteralPath $path) { $null = Assert-PackagePath $path $Root }
        [IO.File]::Open($path, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
    }
    catch [IO.IOException] {
        throw 'Another UnixPS package action is running, or the installation lock is unavailable.'
    }
}
function Initialize-PackageUserFiles {
    $config = Join-Path $Root 'config.psd1'
    if (-not (Test-Path -LiteralPath $config)) {
        [IO.File]::Copy((Join-Path $PackagePath 'config.psd1'), $config, $false)
    } else {
        $null = Assert-PackagePath $config $Root
    }
    $template = Join-Path $PackagePath 'packaging/activate.ps1'
    if (Test-Path -LiteralPath $activation) {
        $null = Assert-PackagePath $activation $Root
        if ([IO.File]::ReadAllText($activation) -cne [IO.File]::ReadAllText($template)) {
            throw 'Activation shim was edited or changed; retain it and review migration explicitly.'
        }
    } else {
        [IO.File]::Copy($template, $activation, $false)
    }
}
$packageLock = $null
try {
    if (Test-Path -LiteralPath $Root) {
        $item = Get-Item -LiteralPath $Root -Force
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Linked installation roots are unsupported.'
        }
    }
    if ($Action -eq 'Recover') {
        $state = Read-PackageState $backup
        if ($PSCmdlet.ShouldProcess($statePath, 'Recover UnixPS version selection from saved state')) {
            $packageLock = Open-PackageLock
            $state = Read-PackageState $backup
            Write-PackageState $state -PreserveBackup
        }
        return
    }
    $state = if (Test-Path -LiteralPath $statePath) {
        Read-PackageState $statePath
    } else {
        $null
    }
    if ($Action -eq 'Install') {
        $inventory = [IO.File]::ReadAllText((Join-Path $PackagePath 'package.json')) | ConvertFrom-Json
        if ($inventory.PackageId -ne 'UnixPS' -or $inventory.Version -notmatch '^\d+\.\d+\.\d+$') {
            throw 'A verified UnixPS runtime payload is required.'
        }
        $seen = @{}
        foreach ($file in $inventory.Files) {
            $path = Assert-PackagePath (Join-Path $PackagePath $file.Path) $PackagePath
            if ($seen.ContainsKey($file.Path) -or (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $file.SHA256) {
                throw "Package inventory mismatch: $($file.Path)"
            }
            $seen[$file.Path] = $true
        }
        foreach ($required in @('UnixPS.psd1', 'config.psd1', 'LICENSE.md', 'licenses/CC-BY-4.0.md', 'licenses/README.md', 'licenses/THIRD-PARTY-NOTICES.md', 'themes/licenses/catppuccin-mocha.txt', 'themes/licenses/dracula.txt', 'themes/licenses/nord.txt', '.github/assets/LICENSE-tabler-icons.txt', 'native/coreutils-color.cs', 'native/watch-process.cs', 'native/graphics.cs', 'commands/system/sysinfo.ps1', 'private/sysinfo.ps1', 'private/watch.ps1', 'private/native.ps1', 'packaging/activate.ps1')) {
            if (-not $seen.ContainsKey($required)) {
                throw "Package lacks required runtime/source/license file: $required"
            }
        }
        $manifest = Test-ModuleManifest (Join-Path $PackagePath 'UnixPS.psd1')
        if ($manifest.Version.ToString() -ne $inventory.Version) {
            throw 'Runtime payload version mismatch.'
        }
        if (-not $PSCmdlet.ShouldProcess($Root, "Install UnixPS $($inventory.Version) without shell activation")) {
            return
        }
        $null = [IO.Directory]::CreateDirectory($Root)
        $packageLock = Open-PackageLock
        $state = if (Test-Path -LiteralPath $statePath) {
            Read-PackageState $statePath
        } else {
            $null
        }
        # Bootstrap updates must not race another installer into a downgrade.
        # Explicit Rollback remains a separate lifecycle action.
        if ($NoDowngrade -and $state -and [version]$state.CurrentVersion -gt [version]$inventory.Version) {
            throw 'A newer UnixPS version is installed; automatic downgrade is refused. Use Rollback explicitly when appropriate.'
        }
        $versions = Join-Path $Root 'versions'
        $null = [IO.Directory]::CreateDirectory($versions)
        if ((Get-Item -LiteralPath $versions -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) {
            throw 'Linked version directories are unsupported.'
        }
        $versionPath = Join-Path $versions $inventory.Version
        if (Test-Path -LiteralPath $versionPath) {
            foreach ($file in $inventory.Files) {
                $installed = Assert-PackagePath (Join-Path $versionPath $file.Path) $versions
                if ((Get-FileHash -LiteralPath $installed -Algorithm SHA256).Hash -ne $file.SHA256) {
                    throw 'Existing version differs from this payload; do not overwrite loaded/edited files.'
                }
            }
            Initialize-PackageUserFiles
            if ($state -and $state.CurrentVersion -eq $inventory.Version) {
                return
            }
            $previous = if ($state) {
                $state.CurrentVersion
            } else {
                ''
            }
            $profiles = @()
            if ($state) {
                $profiles = @($state.Profiles | Where-Object {
                    $_
                })
            }
            Write-PackageState ([ordered]@{
                Schema = 1
                PackageId = 'UnixPS'
                CurrentVersion = $inventory.Version
                PreviousVersion = $previous
                Profiles = $profiles
            })
            return
        }
        $staging = Join-Path $versions ('.staging-'+[guid]::NewGuid().ToString('N'))
        $null = [IO.Directory]::CreateDirectory($staging)
        try {
            foreach ($file in $inventory.Files) {
                $destination = Join-Path $staging $file.Path
                $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($destination))
                [IO.File]::Copy((Join-Path $PackagePath $file.Path), $destination, $false)
            }
            [IO.File]::Copy((Join-Path $PackagePath 'package.json'), (Join-Path $staging 'package.json'), $false)
            Initialize-PackageUserFiles
            [IO.Directory]::Move($staging, $versionPath)
            $previous = if ($state) {
                $state.CurrentVersion
            } else {
                ''
            }
            $profiles = @()
            if ($state) {
                $profiles = @($state.Profiles | Where-Object {
                    $_
                })
            }
            $next = [ordered]@{
                Schema = 1
                PackageId = 'UnixPS'
                CurrentVersion = $inventory.Version
                PreviousVersion = $previous
                Profiles = $profiles
            }
            Write-PackageState $next
        } finally {
            if (Test-Path -LiteralPath $staging) {
                $null = Assert-PackagePath $staging $versions
                Remove-Item -LiteralPath $staging -Recurse -Force
            }
        }
        return
    }
    if (-not $state) {
        throw 'UnixPS is not installed at this root.'
    }
    if (-not $WhatIfPreference) {
        $packageLock = Open-PackageLock
        $state = Read-PackageState $statePath
    }
    $current = Join-Path $Root "versions/$($state.CurrentVersion)"
    if ($Action -eq 'Rollback') {
        if ($state.PreviousVersion -notmatch '^\d+\.\d+\.\d+$' -or -not (Test-Path -LiteralPath (Join-Path $Root "versions/$($state.PreviousVersion)/UnixPS.psd1"))) {
            throw 'Previous UnixPS version is unavailable.'
        }
        if ($PSCmdlet.ShouldProcess($Root, 'Select previous retained UnixPS version')) {
            $previous = $state.PreviousVersion
            $state.PreviousVersion = $state.CurrentVersion
            $state.CurrentVersion = $previous
            Write-PackageState $state
        }
    } elseif ($Action -in @('Activate', 'Deactivate')) {
        $activationProfile = [IO.Path]::GetFullPath($ProfilePath)
        if ($PSCmdlet.ShouldProcess($activationProfile, "$Action UnixPS in this host profile")) {
            if ($Action -eq 'Activate') {
                & (Join-Path $current 'install.ps1') -ProfilePath $activationProfile -ActivationScript $activation
                $state.Profiles = @(@($state.Profiles)+$activationProfile | Where-Object {
                    $_
                } | Select-Object -Unique)
            } else {
                & (Join-Path $current 'uninstall.ps1') -ProfilePath $activationProfile -ActivationScript $activation
                $state.Profiles = @($state.Profiles | Where-Object {
                    $_ -ne $activationProfile
                })
            }
            Write-PackageState $state
        }
    } elseif ($Action -eq 'Uninstall') {
        if (-not $PSCmdlet.ShouldProcess($Root, 'Deactivate recorded profiles and remove managed UnixPS versions; preserve configuration')) {
            return
        }
        $versions = Join-Path $Root 'versions'
        $ownedDirectories = @(Get-ChildItem -LiteralPath $versions -Directory -Force | Where-Object {
            $_.Name -match '^(\d+\.\d+\.\d+|\.staging-[a-f0-9]{32})$'
        })
        # Preflight every target before removing any version/profile. Do not force-close
        # running sessions or follow junctions; retain state when a file is locked.
        foreach ($directory in $ownedDirectories) {
            $null = Assert-PackagePath $directory.FullName $versions
            foreach ($child in @(Get-ChildItem -LiteralPath $directory.FullName -Recurse -Force)) {
                $null = Assert-PackagePath $child.FullName $versions
                if (-not $child.PSIsContainer) {
                    $handle = [IO.File]::Open($child.FullName, [IO.FileMode]::Open, [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
                    $handle.Dispose()
                }
            }
        }
        foreach ($activationProfile in @($state.Profiles | Where-Object {
            $_
        })) {
            & (Join-Path $current 'uninstall.ps1') -ProfilePath $activationProfile -ActivationScript $activation
        }
        foreach ($directory in $ownedDirectories) {
            $null = Assert-PackagePath $directory.FullName $versions
            Remove-Item -LiteralPath $directory.FullName -Recurse -Force
        }
        foreach ($path in @($statePath, $backup, $activation)) {
            if (Test-Path -LiteralPath $path) {
                Remove-Item -LiteralPath $path -Force
            }
        }
    }
} finally {
    if ($packageLock) {
        $packageLock.Dispose()
    }
}
