<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Getting started

Use Windows PowerShell 5.1 or PowerShell 7.7.1 on Windows. Microsoft Coreutils must be independently installed for Unix mode's file/text commands. UnixPS discovers identified Coreutils executables through PATH or installation registration. The bootstrap can offer Coreutils installation through WinGet with separate explicit consent; the module itself does not install dependencies. UnixPS does not edit PATH or configure Oh My Posh. A working Windows .NET Framework C# compiler and writable local launcher cache are required for Unix mode; Native mode bypasses these launchers. Hardware access depends on CIM, Storage and PnpDevice availability and permissions.

## Release bootstrap

> [!IMPORTANT]
> Remote installation becomes available only after bootstrap.ps1 and the first compatible stable release assets are published. Hosted release downloads are not yet qualified. The repository and local archive methods below remain available.

Once published, install or update from the invoking host:

```powershell
irm https://raw.githubusercontent.com/Haru3S/UnixPS/main/bootstrap.ps1 | iex
```

The bootstrap verifies the stable runtime archive and individual inventory hashes before running the existing lifecycle manager. It installs under `$env:LOCALAPPDATA\UnixPS`, preserves configuration, refuses automatic downgrades and activates the current user's current-host profile. Open a new session afterward; the running session is not changed. Windows PowerShell and PowerShell 7 need separate activation invocations.

For review before execution, explicit version selection or installation without profile activation:

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/Haru3S/UnixPS/main/bootstrap.ps1 -OutFile bootstrap.ps1
Get-Content .\bootstrap.ps1
.\bootstrap.ps1
# Alternative installation without activation:
.\bootstrap.ps1 -Version 1.2.0 -NoActivate
```

`-NoActivate` leaves profiles untouched and retains any existing activation. `-NonInteractive` refuses missing dependencies without prompting. Missing Coreutils can be installed through `winget install --id Microsoft.Coreutils --exact --source winget` only with explicit consent; it may require elevation and change Coreutils' own shell integration. Without WinGet, use [Microsoft's releases](https://github.com/microsoft/coreutils/releases) and reopen PowerShell.

Executing the remote command requires trust in the official repository. SHA-256 metadata detects corruption and mismatched artifacts, not independent publisher authenticity; distribution remains unsigned. The installer does not change execution policy or bypass organizational controls. A repository-managed profile block must be removed through its original checkout before switching to package activation. See [bootstrap architecture and security](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/bootstrap.md).

## Repository workflow

Keep the checkout in a stable location, for example `$HOME\.unixps`. Import for the current session:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -NoClobber -DisableNameChecking
sysinfo
ls -lah
```

The included configuration selects Unix mode. Review [precedence](https://github.com/Haru3S/UnixPS/wiki/Coreutils) before using familiar PowerShell short names in scripts. For normal PowerShell precedence instead:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking -ArgumentList Native
UnixPS\type -a ls
```

Activate automatically in the invoking host's current-user/current-host profile only when desired:

```powershell
& "$HOME\.unixps\install.ps1" -WhatIf
& "$HOME\.unixps\install.ps1"
```

The installer appends a recorded import block, preserving existing bytes and unrelated profile components. It does not change execution policy. Run separately in each host requiring activation. Keep the adjacent `.unixps.json` record; retain the checkout while profiles refer to it.

To remove that activation:

```powershell
& "$HOME\.unixps\uninstall.ps1" -WhatIf
& "$HOME\.unixps\uninstall.ps1"
Remove-Module UnixPS
```

Uninstall removes only the exact recorded block. Edited/unrecognized blocks require manual review. User configuration, dependencies and unrelated profile edits remain.

## Runtime archive workflow

Source and runtime ZIPs can be built locally using the [Developer Guide](https://github.com/Haru3S/UnixPS/wiki/Developer-Guide). After extracting a runtime archive, run its manager from the extracted UnixPS directory:

```powershell
.\packaging\manage-package.ps1 -Action Install -WhatIf
.\packaging\manage-package.ps1 -Action Install
.\packaging\manage-package.ps1 -Action Activate
```

Install places managed versions under `$env:LOCALAPPDATA\UnixPS` and keeps user configuration separately. Activate is optional and changes only the selected host profile. Installing a new payload preserves configuration/profile bytes. Use `-Action Rollback` to select the retained previous version, `Recover` for a valid saved state after interrupted pointer changes, `Deactivate` to remove activation, and `Uninstall` to remove managed versions while retaining configuration. Use `-WhatIf` first; close sessions using files being removed. `-Root` and `-ProfilePath` allow explicit per-user fixture targets. See [distribution details](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/distribution.md).

For an installed package, locate the selected manager and run individual actions as needed:

```powershell
$root = Join-Path $env:LOCALAPPDATA UnixPS
$version = (Get-Content "$root\state.json" -Raw | ConvertFrom-Json).CurrentVersion
$manager = Join-Path $root "versions\$version\packaging\manage-package.ps1"
& $manager -Root $root -Action Deactivate
# Alternatively select Rollback, Activate, or Uninstall after reviewing -WhatIf.
```

Uninstall preserves root/config.psd1 and independently installed Coreutils. If state.json is corrupt, locate a known retained version's manager directly and use Recover with a valid saved pointer. A failed profile activation can leave a successfully installed runtime; review the profile and retry Activate or use `-NoActivate`. Differing same-version payloads and edited profile blocks are refused rather than overwritten.

No production MSI or WinGet package is currently supplied. A 1.0.0 foundation does not imply a public binary release.
