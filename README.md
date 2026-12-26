# UnixPS

UnixPS is a Windows-native Unix command compatibility layer for PowerShell by Phoxy Fox. It supplements Microsoft Coreutils with missing utilities, Windows system information, and shared terminal formatting.

## Features

- Shell command discovery and process environment variables.
- Windows memory, processor, storage, USB, and PCI information.
- Process matching and periodic command output.
- Five semantic color themes, including Catppuccin Mocha.
- Plain text and JSON output for information commands.
- Reversible installation for the current user.

## Requirements

Windows and PowerShell 5.1 or newer. Hardware commands use built-in CIM, Storage, and PnpDevice providers; access depends on the host and Windows permissions. Microsoft Coreutils and Oh My Posh remain independently configured. Coreutils' interactive integration requires PowerShell 7.4 or newer.

## Installation

Initial development is ready for review. The live PowerShell profile has not been modified. Review the implementation before running the installer.

To try UnixPS in the current session:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -NoClobber -DisableNameChecking
```

To preview or install profile initialization in the PowerShell host you intend to use:

```powershell
& "$HOME\.unixps\install.ps1" -WhatIf
& "$HOME\.unixps\install.ps1"
```

The installer appends a marked import block to `$PROFILE.CurrentUserCurrentHost`. Existing profile contents, Coreutils integration, and Oh My Posh initialization are preserved. No PATH or execution-policy settings are changed. If script execution is disabled, review your existing PowerShell policy before importing the module.

## Commands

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
pgrep -il 'code|powershell'
watch -n 2 --count 3 { Get-Date }
```

Use `UnixPS\type` because PowerShell's `type` alias continues to resolve to `Get-Content`. Module-qualified names also select UnixPS when another command has the same name. Import with `-NoClobber` to preserve existing functions and cmdlets.

Commands support `--help`. Information commands support `--json`, `--plain`, `--color=auto|always|never`, and `--verbose`. `watch`, `export`, and `unset` have their own options. See the [command guide](.github/wiki/Commands.md) for supported arguments and Windows differences.

## Appearance

Edit [config.psd1](config.psd1), then reload the module:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking
```

Available themes are `Default`, `Volcanic`, `Sakura`, `Classic`, and `Catppuccin`. Set `Appearance.Theme = 'Catppuccin'` to select the Mocha palette from [Catppuccin](https://catppuccin.com/palette/). Theme files define semantic foreground colors and never set a terminal background or change an Oh My Posh theme.

Automatic color stays plain to protect PowerShell pipelines. Use `--color=always` for explicit truecolor styling. `--plain` and `--json` take precedence. `NO_COLOR` disables automatic color; explicit `always` overrides it. Human tables may shorten long fields with `~`; JSON retains complete data. Set `Appearance.Unicode = $false` for ASCII trees and bars.

## Uninstallation

Run in the same PowerShell host used for installation:

```powershell
& "$HOME\.unixps\uninstall.ps1" -WhatIf
& "$HOME\.unixps\uninstall.ps1"
Remove-Module UnixPS
```

Uninstallation removes the recorded import block while preserving unrelated edits. The adjacent `.unixps.json` installation record must remain available. Edited import blocks are left for manual review. User configuration and dependencies are retained.

## Known Issues

- This is a documented subset of Unix command behavior. Unsupported options produce errors.
- Empty environment values are rejected for compatibility with Windows PowerShell 5.1. `unset` removes variables.
- `pgrep` uses .NET regular expressions; inaccessible command lines cannot be matched. It excludes the current PowerShell host.
- `watch` directly invokes commands and does not interpret shell command strings. Use a script block for PowerShell expressions. Use `-n 0.5` or quoted `'-n0.5'` for decimal intervals.
- Hardware transformations are covered by fixtures and read-only comparisons with this machine's Windows providers. Other storage layouts and interactive rendering still need validation.
- PowerShell 7.4+ native byte pipelines are not validated in the available 5.1 host.

## Development

Run the parser checks and Pester suite from the repository:

```powershell
.\tests\run.ps1
```

See [architecture and validation](docs/dev/architecture.md) and [agent context](docs/agents/context.md). The wiki directory holds user documentation for possible future publication; it is not published. Development reports and `CHANGELOG.md` remain local and excluded from Git.
