<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/unixps-on-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/unixps-on-light.svg" />
  <img src=".github/assets/unixps-on-light.svg" alt="UnixPS logo" width="500" />
</picture>
</div>

<h3 align="center">UnixPS</h3>

<h6 align="center">/ˈjuːnɪks ˌpiːˈɛs/</h6>

<p align="center">
  <img src=".github/assets/TransFlag%20Colours.svg" alt="Transgender pride colors" width="400" />
</p>

<p align="center">
  <a href="UnixPS.psd1">
    <img alt="Version 1.2.0" src="https://img.shields.io/badge/Version-1.2.0-FF7800?style=for-the-badge&amp;labelColor=17121F" />
  </a>
  <a href="#requirements">
    <img alt="PowerShell 5.1 or newer" src="https://img.shields.io/badge/PowerShell-5.1%2B-913DFF?style=for-the-badge&amp;labelColor=17121F" />
  </a>
  <a href="#requirements">
    <img alt="Platform Windows" src="https://img.shields.io/badge/Platform-Windows-C044FF?style=for-the-badge&amp;labelColor=17121F" />
  </a>
  <a href="licenses/README.md">
    <img alt="Software license GPL-3.0-or-later" src="https://img.shields.io/badge/License-GPL--3.0--or--later-FF327D?style=for-the-badge&amp;labelColor=17121F" />
  </a>
</p>

**UnixPS** is a Windows-native Unix command compatibility layer for PowerShell by **Phoxy Fox**. It supplements Microsoft Coreutils with missing utilities, Windows system information, and shared terminal formatting.

UnixPS provides twelve complementary commands for discovery, process environment variables, hardware reports, process matching, and periodic output. Information commands support plain text and JSON, automatic terminal colors, and upstream Catppuccin Mocha, Dracula, and Nord palettes. Default inherits the terminal's ANSI colors. UnixPS is a convenience layer, not a Linux environment or complete POSIX implementation.

The 1.0.0 foundation consolidates these interfaces and their validation. Local source/runtime archives are supported; a production MSI, signed distribution, or published WinGet package is not provided.

## 📦 Installing

### Requirements

- Windows; validated on x64 with Windows PowerShell 5.1 and PowerShell 7.7.1. Use PowerShell 7.4+ for native byte-stream preservation. Other architectures/environments remain unqualified.
- Installed Microsoft Coreutils for Unix mode's native file and text commands. UnixPS discovers executables through PATH or installation registration; a multicall command is not required.
- The installed Windows .NET Framework compiler/runtime and a writable local cache for Unix mode's native color launchers. No compiler is downloaded.

Hardware commands use built-in CIM, Storage, and PnpDevice providers; access depends on Windows permissions. Oh My Posh remains independently configured.

### Single-command Installation

> [!IMPORTANT]
> Availability is pending publication of the bootstrap and the first matching stable release. Until those files are published, use the repository method below. Hosted release downloads have not yet been validated.

Once available, run in the PowerShell host you want to configure:

```powershell
irm https://raw.githubusercontent.com/Haru3S/UnixPS/main/bootstrap.ps1 | iex
```

The installer verifies the latest stable runtime archive, installs for the current user and adds managed activation to that host's profile. Open a new PowerShell session afterward. Repeating the command upgrades safely while preserving configuration; newer installed versions are not silently downgraded. The running session is not imported or changed.

To download and inspect first, select a version, or skip profile activation:

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/Haru3S/UnixPS/main/bootstrap.ps1 -OutFile bootstrap.ps1
Get-Content .\bootstrap.ps1
.\bootstrap.ps1
# Optional alternative invocation:
.\bootstrap.ps1 -Version 1.2.0 -NoActivate
```

Remote execution requires trust in the official repository. SHA-256 checks detect corruption and mismatched artifacts; checksums beside an archive do not independently authenticate its publisher. Distribution remains unsigned. The bootstrap does not change execution policy or bypass security controls. Missing Microsoft Coreutils requires separate consent before WinGet installation, which may request elevation. Use `-NonInteractive` to refuse missing dependencies without prompting. See [installation and security details](docs/dev/bootstrap.md).

### Repository Installation — Current Session

With the project stored at `$HOME\.unixps`, import UnixPS into your current PowerShell session:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -NoClobber -DisableNameChecking
```

### Repository Profile Initialization

Run the installer in the PowerShell host you intend to use:

```powershell
& "$HOME\.unixps\install.ps1" -WhatIf
& "$HOME\.unixps\install.ps1"
```

The installer appends a marked import block to `$PROFILE.CurrentUserCurrentHost`, preserving existing profile contents, Coreutils integration, and Oh My Posh initialization. It does not change PATH or execution policy. If script execution is disabled, review your existing PowerShell policy before importing.

### Runtime Package

The local runtime archive provides versioned per-user installation with configuration stored separately from package files. Install and optional profile activation are separate actions; upgrades preserve configuration and activation bytes. Rollback, recovery, and removal are available through the package manager. See [Getting Started](.github/wiki/Getting-Started.md) for both workflows and [distribution details](docs/dev/distribution.md) for recovery limits.

### Updating and Removing a Runtime Installation

After remote installation, run the bootstrap again to update. For manual activation, deactivation, rollback or removal, use the selected installed version's lifecycle manager:

```powershell
$root = Join-Path $env:LOCALAPPDATA UnixPS
$version = (Get-Content "$root\state.json" -Raw | ConvertFrom-Json).CurrentVersion
$manager = Join-Path $root "versions\$version\packaging\manage-package.ps1"
& $manager -Root $root -Action Uninstall -WhatIf
# Remove managed files and activation while retaining configuration:
& $manager -Root $root -Action Uninstall
```

Use `-Action Activate`, `Deactivate`, `Rollback` or `Recover` individually when needed. Close sessions using managed files before removal. Existing repository-managed profile entries must be deactivated through their original checkout before switching to package activation. See [Getting Started](.github/wiki/Getting-Started.md) for maintenance and recovery.
### Repository Uninstalling

Run in the same PowerShell host used for installation:

```powershell
& "$HOME\.unixps\uninstall.ps1" -WhatIf
& "$HOME\.unixps\uninstall.ps1"
Remove-Module UnixPS
```

Uninstallation removes the recorded import block while preserving unrelated edits. Keep the adjacent `.unixps.json` installation record available. Edited import blocks are left for manual review; user configuration and dependencies are retained.

## 📖 How to Use

### Commands

| Command | Purpose |
| --- | --- |
| `which` | Locate external commands and PowerShell scripts. |
| `type` | Identify aliases, functions, cmdlets, scripts, and applications. |
| `export` | Set process environment variables with `NAME=VALUE`. |
| `unset` | Remove process environment variables. |
| `free` | Show physical memory and allocated pagefile usage. |
| `lscpu` | Show processor information for each socket. |
| `lsblk` | Show Windows disks, partitions, and associated volumes. |
| `lsusb` | Show present USB PnP device records. |
| `lspci` | Show present PCI PnP device records. |
| `sysinfo` | Share concise CPU, GPU, RAM, motherboard, and physical storage specifications. |
| `pgrep` | Match running process names or command lines. |
| `watch` | Periodically invoke a command or script block. |

```powershell
which -a powershell
UnixPS\type -a ls
export 'EDITOR=nvim'
unset EDITOR
free -h --verbose
lscpu --json
lsblk -f
lsusb -v
lspci
sysinfo --full --partitions
pgrep -il 'code|powershell'
watch -n 2 --count 3 { Get-Date }
```

> [!TIP]
> Every command supports `--help`. Information commands also support `--json`, `--plain`, `--color=auto|always|never`, and `--verbose`. See the [command guide](.github/wiki/Commands.md) for supported arguments and Windows differences.

`sysinfo` hides partitions by default. `--full` adds hardware details; `--partitions` and `--no-partitions` independently control partition visibility. `--copy` copies the selected text or JSON report without ANSI while still printing it. GPU dedicated memory and the shared-memory limit remain separate; missing values stay unknown. Review optional mount paths before sharing. See [command syntax and examples](.github/wiki/Commands.md) for all twelve commands.

### Command Precedence

Choose a mode in [config.psd1](config.psd1). The included configuration selects `Unix`.

| Mode | Behavior |
| --- | --- |
| `Unix` | Prefer UnixPS commands and discovered native Coreutils executables using reversible aliases. `ls -lah` invokes native ls; `type` invokes UnixPS. |
| `Native` | Keep standard PowerShell precedence. Use `UnixPS\type` to bypass the Get-Content alias. |

To use Native mode for an import:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking -ArgumentList Native
```

> [!IMPORTANT]
> Unix mode changes short names in scripts as well as interactive use. Scripts using `ls -Filter`, `cat`, `sort`, or `type` as PowerShell aliases should use full cmdlet names such as `Get-ChildItem`, `Get-Content`, and `Sort-Object`, or run in Native mode.

Existing functions are masked rather than overwritten with `-NoClobber`. Unloading restores aliases still owned by UnixPS and preserves later user edits. Constant and caller-local aliases can retain priority.

Unconflicted UnixPS commands now import as real module functions, so `Get-Command -Module UnixPS` exposes all twelve in the ordinary PowerShell 7 session. Windows PowerShell 5.1 retains an alias for its built-in `AllScope` `type` command and exposes eleven; `(Get-Module UnixPS).ExportedCommands` and module-qualified invocation retain all twelve. Caller-created conflicts can hide further names under normal PowerShell precedence.

Coreutils aliases target executables, preserving native argument handling, exit codes, and supported byte pipelines. Color-capable commands use a small native launcher; other commands stay direct. No PowerShell wrapper function or input rewriting is added.

### Appearance

Edit [config.psd1](config.psd1), then reload the module:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking
```

| Theme | Appearance |
| --- | --- |
| `Default` | Inherits the terminal's ANSI palette and default foreground. |
| `Catppuccin Mocha` | Upstream Mocha palette; selected by the configured `Catppuccin` alias. |
| `Dracula` | Upstream Dracula palette. |
| `Nord` | Upstream Nord palette. |

Palettes retain upstream colors, attribution, and licenses. Themes apply semantic foreground colors without changing the terminal background, Windows Terminal settings, or Oh My Posh configuration. See [theme sources, migration, and extension](docs/dev/themes.md).

UnixPS automatically colors direct output in supported terminals. Captures, pipes, redirection, plain output, and JSON remain uncolored. `NO_COLOR` suppresses automatic color; `--color=always` forces styling and `--color=never` disables it. JSON/plain take precedence. `--colour` is an equivalent alias in UnixPS-owned commands; native executable spellings follow the upstream utility.

Human tables share available width and wrap long values. Set `Appearance.Unicode = $false` for ASCII trees and bars.

In Unix mode, native `ls -lah` and `grep` color terminal output automatically. Explicit native color arguments keep their upstream behavior. Pipes, redirection, `NO_COLOR`, and configured `Never` suppress implicit native colors. Configured `Always` still keeps native defaults terminal-sensitive; use explicit `--color=always` to force color into a pipe.

Native launchers use child-only theme palettes unless existing `LS_COLORS`/`GREP_COLORS` is set. First import builds a local cache; each wrapped call adds one .NET process. Native mode/direct paths bypass launchers. See [Coreutils integration](.github/wiki/Coreutils.md) for build requirements, streams and color limits.

### Known Limitations

- UnixPS implements a documented subset of Unix behavior; unsupported options produce errors.
- Empty environment values are rejected for Windows PowerShell 5.1 compatibility. Use `unset` to remove variables.
- `pgrep` uses .NET regular expressions, excludes the current host, and cannot match inaccessible command lines.
- `watch` repaints on terminal resize and supports Q/Ctrl+C cancellation of direct native exe snapshots and their owned descendants. Script blocks keep caller-session semantics; Q/resize polling waits while a script block is blocked, and ordinary host Ctrl+C remains available. Use `-n 0.5` or quoted `'-n0.5'` for decimal intervals. See [watch lifecycle and limits](docs/dev/watch.md).
- Hardware output uses reported Windows data. Complex storage layouts need broader validation; missing PCI addresses and segments are never inferred. PCI records sort by numeric bus/device/function, with unknown addresses last.
- Clipboard access depends on the session. `sysinfo` minimizes identifiers, while other inventory commands' JSON/verbose output intentionally retains raw Windows IDs.
- Unusual dynamic invocation or custom hosts can require `--plain` or explicit color. Default contrast depends on the terminal palette; RGB themes need truecolor support.

## 📖 Documentation

The [documentation home](.github/wiki/Home.md) links the complete portable Markdown guide:

- [Getting Started](.github/wiki/Getting-Started.md) and [Command Reference](.github/wiki/Commands.md).
- [Configuration](.github/wiki/Configuration.md), [Appearance](.github/wiki/Appearance.md), and [Coreutils Integration](.github/wiki/Coreutils.md).
- [Compatibility](.github/wiki/Compatibility.md), [Troubleshooting](.github/wiki/Troubleshooting.md), and [Developer Guide](.github/wiki/Developer-Guide.md).

The Markdown sources remain available locally. [Wiki synchronization](docs/dev/wiki-synchronization.md) publishes them one-way through GitHub Actions after relevant changes reach main, with a manual retry option. Centralized Phoxel Wiki integration remains separate.

## 🖼️ Screenshots

![UnixPS sysinfo displaying CPU, GPU, RAM, motherboard and physical storage specifications](.github/assets/screenshots/sysinfo-summary.png)

![UnixPS lsusb and lspci displaying USB devices and PCI bus, device and function addresses](.github/assets/screenshots/device-tools.png)

## 🛠️ Development

Run the parser checks, Pester suite, and integration checks from the repository:

```powershell
.\tests\run.ps1
.\tests\run.ps1 -Extended
```

The extended suite adds native interoperability, module lifecycle, legal/source integrity, package install/upgrade/recovery/removal, watch ownership, and actual ConPTY resize/cancellation checks in isolated child hosts. The suite runs under Windows PowerShell 5.1 and PowerShell 7.7.1. Native host byte pipelines require 7.4+; launcher handle forwarding is tested independently on both hosts. Optional read-only provider comparisons are in `tests/live.ps1`; color/theme terminal checks are in `tests/terminal.ps1`, `tests/native-color-terminal.ps1`, and `tests/theme-terminal.ps1`.

See [architecture and validation](docs/dev/architecture.md), [source conventions](docs/dev/source-conventions.md), and the [installed command coverage audit](docs/dev/command-coverage.md) for implementation details.

Create local archives with `.\build\package.ps1 -Kind Source` or `-Kind Runtime`. Both retain required source/legal material and notices; runtime excludes development infrastructure. See [distribution design](docs/dev/distribution.md), [licensing](docs/dev/licensing.md), and [startup benchmark methodology](docs/dev/performance.md).

## ⚖️ Licensing

All original code, configuration, installation/packaging scripts, code examples in documentation are licensed under **GNU GPL version 3 or, at your option, any later version** (`GPL-3.0-or-later`); see [LICENSE.md](LICENSE.md). Original documentation prose is licensed under [Creative Commons Attribution 4.0 International](licenses/CC-BY-4.0.md) (`CC-BY-4.0`), with attribution to **Phoxy Fox**.

Third-party material retains its original terms, copyrights, and notices. See the [licensing boundaries](licenses/README.md) and [third-party notices](licenses/THIRD-PARTY-NOTICES.md). These are separate grants for different material, rather than a choice of either license for the whole repository. Independently installed dependencies are not relicensed or bundled.

## 🌟 Credits

Author: **Phoxy Fox**

Project artwork: **Phoxy Fox**. [Asset sources and attribution](.github/assets/README.md).

Native file and text commands: **Microsoft Coreutils**

Color schemes: **Catppuccin**, **Dracula**, and **Nord**. Upstream authors, pinned definitions, and retained license notices are listed in the [theme documentation](docs/dev/themes.md#upstream-definitions-and-attribution).

---

<div align="center">
<picture>
  <source media="(prefers-color-scheme: dark)" srcset=".github/assets/phoxel-logo-gradient-on-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset=".github/assets/phoxel-logo-gradient-on-light.svg" />
  <img src=".github/assets/phoxel-logo-gradient-on-light.svg" alt="Phoxel logo" width="240" />
</picture>
</div>
