# SPDX-License-Identifier: GPL-3.0-or-later
[CmdletBinding()]
param(
    [Alias('Version')][string]$UnixPSBootstrapVersion,
    [Alias('Root')][string]$UnixPSBootstrapRoot,
    [Alias('ProfilePath')][string]$UnixPSBootstrapProfilePath = $PROFILE.CurrentUserCurrentHost,
    [Alias('NoActivate')][switch]$UnixPSBootstrapNoActivate,
    [Alias('NonInteractive')][switch]$UnixPSBootstrapNonInteractive
)

# Keep the irm | iex entry point self-contained and its helpers out of the
# caller's session. No helper or lifecycle code is fetched from mutable main.
& {
    param($Options)
    $ErrorActionPreference = 'Stop'
    $temporary = $null
    $installed = $false
    $oldProtocol = [Net.ServicePointManager]::SecurityProtocol
    function Assert-InstallerPath([string]$Path) {
        $full = [IO.Path]::GetFullPath($Path)
        $candidate = $full
        while ($candidate) {
            if (Test-Path -LiteralPath $candidate) {
                $item = Get-Item -LiteralPath $candidate -Force
                if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                    throw 'Linked installation, profile or temporary paths are unsupported.'
                }
            }
            $parent = Split-Path $candidate -Parent
            if ($parent -eq $candidate) { break }
            $candidate = $parent
        }
        return $full
    }
    function Test-CoreutilsAvailable {
        $directories = @(@(Get-Command ls.exe -CommandType Application -All -ErrorAction SilentlyContinue) | ForEach-Object {
            [IO.Path]::GetDirectoryName($_.Source)
        })
        foreach ($key in @('HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall',
            'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall')) {
            foreach ($entry in @(Get-ChildItem -LiteralPath $key -ErrorAction SilentlyContinue)) {
                $registration = Get-ItemProperty -LiteralPath $entry.PSPath -ErrorAction SilentlyContinue
                if ($registration.DisplayName -like 'Coreutils for Windows*' -and $registration.InstallLocation) {
                    $directories += Join-Path $registration.InstallLocation 'bin'
                }
            }
        }
        foreach ($directory in @($directories | Select-Object -Unique)) {
            $probe = Join-Path $directory 'ls.exe'
            if ([IO.File]::Exists($probe) -and [Diagnostics.FileVersionInfo]::GetVersionInfo($probe).ProductName -eq 'coreutils') {
                return $true
            }
        }
        return $false
    }
    function Receive-InstallerFile([uri]$Uri, [string]$Destination, [switch]$Metadata) {
        $current = $Uri
        for ($hop = 0; $hop -le 5; $hop++) {
            $allowed = if ($Metadata) {
                $current.Host -ceq 'api.github.com' -and $current.AbsolutePath.StartsWith('/repos/Haru3S/UnixPS/releases/', [StringComparison]::Ordinal)
            } else {
                ($current.Host -ceq 'github.com' -and $current.AbsolutePath.StartsWith('/Haru3S/UnixPS/releases/download/', [StringComparison]::Ordinal)) -or
                $current.Host -cin @('release-assets.githubusercontent.com', 'objects.githubusercontent.com')
            }
            if (-not $allowed -or $current.Scheme -cne 'https' -or $current.Port -ne 443 -or $current.UserInfo -or $current.Fragment) {
                throw 'Release download destination is not an approved GitHub HTTPS endpoint.'
            }
            $response = $null
            try {
                $response = Invoke-WebRequest -Uri $current.AbsoluteUri -OutFile $Destination -PassThru -UseBasicParsing -MaximumRedirection 0 -TimeoutSec 120 -UserAgent 'UnixPS-Installer' -Headers @{
                    Accept = 'application/vnd.github+json'
                    'X-GitHub-Api-Version' = '2026-03-10'
                } -ErrorAction SilentlyContinue
            } catch {
                $response = $_.Exception.Response
                if (-not $response -or [int]$response.StatusCode -notin @(301, 302, 303, 307, 308)) {
                    throw 'Release download failed. Check network access, published assets and GitHub API rate limits; retry later. No repository snapshot fallback is used.'
                }
            }
            # 5.1 reports the redirect limit as a nonterminating error but returns
            # the 3xx response; Stop discards it. 7 throws with Response instead.
            if (-not $response) { throw 'Release download failed. Check network access, published assets and GitHub API rate limits; retry later.' }
            if ([int]$response.StatusCode -eq 200) { return }
            if ([int]$response.StatusCode -notin @(301, 302, 303, 307, 308)) { throw 'Unexpected release download response.' }
            $location = [string]$response.Headers.Location
            if (-not $location) { throw 'Release redirect has no destination.' }
            $current = [uri]::new($current, $location)
        }
        throw 'Too many release download redirects.'
    }
    function Assert-ReleaseVersion([string]$Value) {
        if ($Value -cnotmatch '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$') {
            throw 'A stable MAJOR.MINOR.PATCH version is required.'
        }
        $null = [version]::Parse($Value)
    }
    function Get-VerifiedPayload([string]$ArchivePath, [string]$Destination, [string]$ExpectedVersion) {
        Add-Type -AssemblyName System.IO.Compression.FileSystem
        $archive = [IO.Compression.ZipFile]::OpenRead($ArchivePath)
        try {
            $entries = @{}
            [long]$total = 0
            if ($archive.Entries.Count -gt 512) { throw 'Runtime archive has too many entries.' }
            foreach ($entry in $archive.Entries) {
                $name = $entry.FullName
                # Packages contain only files under one root. Reject Windows path
                # aliases, ADS, links and duplicate case before creating any files.
                if (-not $name.StartsWith('UnixPS/', [StringComparison]::Ordinal) -or $name -match '[\\<>:"|?*\x00-\x1f]' -or $name.EndsWith('/')) {
                    throw 'Unsafe runtime archive path.'
                }
                foreach ($part in $name.Split('/')) {
                    if (-not $part -or $part -in @('.', '..') -or $part -match '[ .]$|^[ ]|^(?i:CON|PRN|AUX|NUL|CONIN\$|CONOUT\$|COM[1-9\u00b9\u00b2\u00b3]|LPT[1-9\u00b9\u00b2\u00b3])(?:\.|$)') {
                        throw 'Unsafe runtime archive path.'
                    }
                }
                $type = ($entry.ExternalAttributes -shr 16) -band 61440
                if ($type -notin @(0, 32768) -or ($entry.ExternalAttributes -band 1024)) { throw 'Linked or special runtime archive entry.' }
                if ($entries.ContainsKey($name)) { throw 'Duplicate runtime archive path.' }
                $entries[$name] = $entry
                $total += $entry.Length
                if ($entry.Length -gt 67108864 -or $total -gt 134217728) { throw 'Runtime archive exceeds extraction limits.' }
            }
            $inventoryEntry = $entries['UnixPS/package.json']
            if (-not $inventoryEntry -or $inventoryEntry.Length -gt 1048576) { throw 'Runtime inventory is missing or oversized.' }
            $reader = [IO.StreamReader]::new($inventoryEntry.Open())
            try { $inventory = $reader.ReadToEnd() | ConvertFrom-Json } finally { $reader.Dispose() }
            if ($inventory.PackageId -cne 'UnixPS' -or $inventory.Version -cne $ExpectedVersion -or -not $inventory.Files) {
                throw 'Invalid runtime package metadata or archive/version mismatch.'
            }
            $seen = @{}
            foreach ($file in $inventory.Files) {
                $name = 'UnixPS/' + $file.Path
                if ($file.Path -eq 'package.json' -or $seen.ContainsKey($name) -or -not $entries.ContainsKey($name) -or $file.SHA256 -notmatch '^[a-fA-F0-9]{64}$') {
                    throw 'Invalid runtime package inventory.'
                }
                $seen[$name] = $true
            }
            if ($seen.Count -ne $entries.Count - 1) { throw 'Unexpected unlisted runtime archive contents.' }
            foreach ($required in @('UnixPS.psd1', 'UnixPS.psm1', 'version.txt', 'config.psd1', 'install.ps1', 'uninstall.ps1', 'private/profile.ps1', 'packaging/manage-package.ps1',
                'LICENSE.md', 'licenses/CC-BY-4.0.md', 'licenses/README.md', 'licenses/THIRD-PARTY-NOTICES.md', 'themes/licenses/catppuccin-mocha.txt', 'themes/licenses/dracula.txt',
                'themes/licenses/nord.txt', '.github/assets/LICENSE-tabler-icons.txt', 'native/coreutils-color.cs', 'native/watch-process.cs', 'native/graphics.cs',
                'commands/system/sysinfo.ps1', 'private/sysinfo.ps1', 'private/watch.ps1', 'private/native.ps1', 'packaging/activate.ps1')) {
                if (-not $seen.ContainsKey('UnixPS/' + $required)) { throw "Runtime package lacks required file: $required" }
            }
            # Extraction happens only after the complete namespace preflight and
            # archive checksum. Every extracted byte is then checked before code runs.
            foreach ($entry in $archive.Entries) {
                $path = Join-Path $Destination $entry.FullName
                $null = [IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($path))
                $inputStream = $entry.Open()
                try {
                    $outputStream = [IO.File]::Open($path, [IO.FileMode]::CreateNew)
                    try {
                        $buffer = New-Object byte[] 65536
                        [long]$remaining = $entry.Length
                        while (($read = $inputStream.Read($buffer, 0, $buffer.Length)) -gt 0) {
                            $remaining -= $read
                            if ($remaining -lt 0) { throw 'Runtime entry exceeds its declared size.' }
                            $outputStream.Write($buffer, 0, $read)
                        }
                        if ($remaining -ne 0) { throw 'Truncated runtime archive entry.' }
                    } finally { $outputStream.Dispose() }
                } finally { $inputStream.Dispose() }
            }
            $payload = Join-Path $Destination 'UnixPS'
            foreach ($file in $inventory.Files) {
                if ((Get-FileHash -LiteralPath (Join-Path $payload $file.Path) -Algorithm SHA256).Hash -ine $file.SHA256) {
                    throw 'Runtime package inventory hash mismatch; no package code was executed.'
                }
            }
            $manifest = Import-PowerShellDataFile (Join-Path $payload 'UnixPS.psd1')
            if ($manifest.ModuleVersion -cne $ExpectedVersion -or [IO.File]::ReadAllText((Join-Path $payload 'version.txt')).Trim() -cne $ExpectedVersion) {
                throw 'Runtime manifest/version mismatch.'
            }
            return $payload
        } finally { $archive.Dispose() }
    }
    try {
        if ($env:OS -ne 'Windows_NT' -or $PSVersionTable.PSVersion -lt [version]'5.1' -or $PSVersionTable.PSVersion.Major -notin @(5, 7)) {
            throw 'UnixPS requires Windows PowerShell 5.1 or PowerShell 7 on Windows.'
        }
        if ($ExecutionContext.SessionState.LanguageMode -ne 'FullLanguage') { throw 'UnixPS installation requires FullLanguage; do not bypass organizational security controls.' }
        if (-not $Options.Root) {
            if (-not $env:LOCALAPPDATA) { throw 'LOCALAPPDATA is unavailable; specify a current-user installation Root.' }
            $Options.Root = Join-Path $env:LOCALAPPDATA 'UnixPS'
        }
        $installRoot = Assert-InstallerPath $Options.Root
        if ($installRoot.TrimEnd('\') -eq [IO.Path]::GetPathRoot($installRoot).TrimEnd('\')) { throw 'Use a dedicated installation directory.' }
        if (-not $Options.NoActivate) { $null = Assert-InstallerPath $Options.ProfilePath }
        if ($Options.Version) { Assert-ReleaseVersion $Options.Version }
        Write-Host 'UnixPS Installer'
        if (-not (Test-CoreutilsAvailable)) {
            $guidance = 'Microsoft Coreutils is required. Run: winget install --id Microsoft.Coreutils --exact --source winget. Without WinGet, use https://github.com/microsoft/coreutils/releases and reopen PowerShell.'
            Write-Host $guidance
            $winget = Get-Command winget.exe -CommandType Application -ErrorAction SilentlyContinue
            if ($Options.NonInteractive -or -not $winget) { throw $guidance }
            $answer = Read-Host 'Install Microsoft Coreutils with WinGet? This may request elevation and change its shell integration. [y/N]'
            if ($answer -notin @('y', 'yes')) { throw 'Dependency installation declined. UnixPS was not installed.' }
            & $winget.Source install --id Microsoft.Coreutils --exact --source winget
            if ($LASTEXITCODE -ne 0 -or -not (Test-CoreutilsAvailable)) { throw 'Coreutils installation failed or is not discoverable. Reopen PowerShell and retry.' }
        }
        $compiler = @('Framework64', 'Framework') | Where-Object {
            Test-Path -LiteralPath (Join-Path ([Environment]::GetFolderPath('Windows')) "Microsoft.NET/$_/v4.0.30319/csc.exe") -PathType Leaf
        }
        if (-not $compiler) { throw 'Unix mode requires the Windows .NET Framework C# compiler. Restore the Windows component before installing.' }
        Write-Host 'Checking requirements... OK'
        [Net.ServicePointManager]::SecurityProtocol = $oldProtocol -bor [Net.SecurityProtocolType]::Tls12
        $tempRoot = Assert-InstallerPath ([IO.Path]::GetTempPath())
        $temporary = Join-Path $tempRoot ('UnixPS-install-' + [guid]::NewGuid().ToString('N'))
        $null = [IO.Directory]::CreateDirectory($temporary)
        $metadataPath = Join-Path $temporary 'release.json'
        $endpoint = if ($Options.Version) { 'tags/v' + $Options.Version } else { 'latest' }
        Receive-InstallerFile -Uri "https://api.github.com/repos/Haru3S/UnixPS/releases/$endpoint" -Destination $metadataPath -Metadata
        if ((Get-Item -LiteralPath $metadataPath).Length -gt 1048576) { throw 'Oversized release metadata.' }
        $release = [IO.File]::ReadAllText($metadataPath) | ConvertFrom-Json
        if ($release.draft -isnot [bool] -or $release.prerelease -isnot [bool] -or $release.draft -or $release.prerelease -or $release.tag_name -cnotmatch '^v(.+)$') {
            throw 'Release metadata must identify a published stable version.'
        }
        $resolvedVersion = $release.tag_name.Substring(1)
        Assert-ReleaseVersion $resolvedVersion
        if ($Options.Version -and $Options.Version -cne $resolvedVersion) { throw 'Requested release version does not match metadata.' }
        $prefix = "https://github.com/Haru3S/UnixPS/releases/download/v$resolvedVersion/"
        $runtimeName = "UnixPS-$resolvedVersion-runtime.zip"
        $sourceName = "UnixPS-$resolvedVersion-source.zip"
        $checksumName = 'SHA256SUMS.txt'
        Write-Host "Resolving stable release... $resolvedVersion"
        foreach ($name in @($runtimeName, $checksumName)) {
            $assets = @($release.assets | Where-Object { $_.name -ceq $name })
            if ($assets.Count -ne 1 -or $assets[0].state -cne 'uploaded' -or $assets[0].size -le 0 -or
                $assets[0].browser_download_url -cne ($prefix + $name)) { throw "Missing or invalid release asset: $name" }
            $limit = if ($name -eq $checksumName) { 1024 } else { 104857600 }
            if ($assets[0].size -gt $limit) { throw 'Release asset exceeds download limits.' }
            $destination = Join-Path $temporary $name
            Receive-InstallerFile -Uri ($prefix + $name) -Destination $destination
            if ((Get-Item -LiteralPath $destination).Length -ne $assets[0].size) { throw 'Incomplete release download.' }
        }
        Write-Host 'Downloading release files... OK'
        $hashes = @{}
        foreach ($line in [IO.File]::ReadAllLines((Join-Path $temporary $checksumName))) {
            if ($line -cnotmatch '^([a-f0-9]{64})  (UnixPS-[0-9]+\.[0-9]+\.[0-9]+-(?:source|runtime)\.zip)$' -or $hashes.ContainsKey($Matches[2])) {
                throw 'Invalid published checksum metadata.'
            }
            $hashes[$Matches[2]] = $Matches[1]
        }
        if ($hashes.Count -ne 2 -or -not $hashes.ContainsKey($runtimeName) -or -not $hashes.ContainsKey($sourceName)) { throw 'Checksum metadata/version mismatch.' }
        $archivePath = Join-Path $temporary $runtimeName
        if ((Get-FileHash -LiteralPath $archivePath -Algorithm SHA256).Hash -ine $hashes[$runtimeName]) { throw 'Runtime archive checksum mismatch; nothing was extracted.' }
        $payload = Get-VerifiedPayload $archivePath (Join-Path $temporary 'payload') $resolvedVersion
        Write-Host 'Verifying package integrity... OK'
        $null = Assert-InstallerPath $installRoot
        $manager = Join-Path $payload 'packaging/manage-package.ps1'
        & $manager -Action Install -Root $installRoot -PackagePath $payload -NoDowngrade
        $installed = $true
        Write-Host 'Installing UnixPS... OK'
        if (-not $Options.NoActivate) {
            & $manager -Action Activate -Root $installRoot -ProfilePath $Options.ProfilePath
            Write-Host 'Activating PowerShell profile... OK'
        }
    } catch {
        $global:LASTEXITCODE = 1
        $recovery = if ($installed) { ' The runtime was installed, but activation did not finish. Review existing profile records and retry activation, or rerun with -NoActivate.' } else { '' }
        throw "UnixPS installation failed: $($_.Exception.Message)$recovery"
    } finally {
        [Net.ServicePointManager]::SecurityProtocol = $oldProtocol
        if ($temporary -and (Test-Path -LiteralPath $temporary)) {
            # This random child was created by this invocation; reject replacement
            # links before cleanup rather than following an unexpected target.
            try {
                $null = Assert-InstallerPath $temporary
                # Windows scanners can briefly hold freshly written scripts.
                # Retry only cleanup I/O; never retry or hide lifecycle failures.
                for ($attempt = 0; $attempt -lt 20; $attempt++) {
                    try {
                        Remove-Item -LiteralPath $temporary -Recurse -Force
                        break
                    } catch [IO.IOException] {
                        if ($attempt -eq 19) { throw }
                        Start-Sleep -Milliseconds 250
                    }
                }
            } catch {
                $global:LASTEXITCODE = 1
                throw "Installer cleanup failed; inspect temporary directory $temporary. $($_.Exception.Message)"
            }
        }
    }
    $global:LASTEXITCODE = 0
    Write-Host "UnixPS $resolvedVersion installed successfully."
    if (-not $Options.NoActivate) { Write-Host 'Open a new PowerShell session to begin.' }
    else { Write-Host 'Profile activation was not requested. Use the installed lifecycle manager to activate later.' }
} @{
    Version = $UnixPSBootstrapVersion
    Root = $UnixPSBootstrapRoot
    ProfilePath = $UnixPSBootstrapProfilePath
    NoActivate = $UnixPSBootstrapNoActivate
    NonInteractive = $UnixPSBootstrapNonInteractive
}
