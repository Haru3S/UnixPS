# UnixPS

UnixPS is a Windows-native Unix command compatibility layer for PowerShell by Phoxy Fox. It supplements Microsoft Coreutils with missing utilities, Windows system information, and shared terminal formatting.

## Features

- Shell command discovery and process environment variables.
- Windows memory, processor, storage, USB, and PCI information.
- Process matching and periodic command output.
- Five semantic color themes, including Catppuccin Mocha.
- Plain text and JSON output for information commands.
- Reversible installation for the current user.
- Configurable Unix and Native command precedence.

## Requirements

Windows and PowerShell 5.1 or newer. PowerShell 7.4+ is required for native byte-stream preservation. Hardware commands use built-in CIM, Storage, and PnpDevice providers; access depends on Windows permissions. Unix mode discovers installed Microsoft Coreutils executables through PATH or installation registration. Oh My Posh remains independently configured.

## Installation

The owner has installed UnixPS successfully under PowerShell 7.7.1 and verified automatic import and Oh My Posh. This refinement pass does not modify the live profile. An observed startup conflict disappeared after the owner removed Inshellisense initialization; its internal cause has not been established.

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

## Command Precedence

The owner's configuration uses `Compatibility.CommandMode = 'Unix'`:

| Mode | Behavior |
| --- | --- |
| `Unix` | Prefer UnixPS commands and discovered native Coreutils executables using reversible aliases. `ls -lah` invokes native ls; `type` invokes UnixPS. |
| `Native` | Keep standard PowerShell precedence. Use `UnixPS\type` to bypass the Get-Content alias. |

Set the mode in [config.psd1](config.psd1), or temporarily import Native mode:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking -ArgumentList Native
```

Unix mode intentionally changes short names in scripts as well as interactive use. Existing scripts using `ls -Filter`, `cat`, `sort`, or `type` as PowerShell aliases should use full cmdlet names such as `Get-ChildItem`, `Get-Content`, and `Sort-Object`, or run in Native mode. Existing functions are masked rather than overwritten when imported with `-NoClobber`. Unloading restores aliases still owned by UnixPS and preserves later user edits. Constant aliases and caller-local aliases can retain priority.

Coreutils aliases target executables directly, preserving PowerShell's native argument handling, exit codes, and supported byte pipelines. No wrapper functions, PSReadLine hook, PATH modification, or command rewriting is added. A multicall command is not required.

Commands support `--help`. Information commands support `--json`, `--plain`, `--color=auto|always|never`, and `--verbose`. `watch`, `export`, and `unset` have their own options. See the [command guide](.github/wiki/Commands.md) for supported arguments and Windows differences.

## Appearance

Edit [config.psd1](config.psd1), then reload the module:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking
```

Available themes are `Default`, `Volcanic`, `Sakura`, `Classic`, and `Catppuccin`. The owner's configuration selects Catppuccin Mocha from [Catppuccin](https://catppuccin.com/palette/). Theme files define semantic foreground colors and never set a terminal background or change an Oh My Posh theme.

UnixPS automatically colors direct output in a supported interactive terminal. Captures, pipes, redirection, plain output, and JSON remain uncolored. `NO_COLOR` suppresses automatic color. `--color=always` forces styling, `--color=never` disables it, and JSON/plain take precedence. Human tables share available width and wrap long values. Set `Appearance.Unicode = $false` for ASCII trees and bars.

Native Coreutils keeps its own color behavior. Its ls defaults to no color; `LS_COLORS` selects colors but does not enable them. Use `ls -lah --color=auto` for terminal-sensitive native colors. The installed implementation can suppress even forced colors for `TERM=dumb`. UnixPS preserves native invocation instead of adding a function wrapper or globally forcing color in other applications.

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
- Hardware information is covered by fixtures and read-only Windows-provider comparisons. EFI filesystem fallback uses reported volume metadata and never mounts a partition. Complex storage layouts still need broader validation.
- USB output groups composite interfaces only when Windows reports a present parent. PCI BDF is shown only when valid Windows bus/address properties exist; PCI segment remains unknown.
- Automatic-color detection covers ordinary calls, assignments, pipelines, redirection, and consumed caller functions. Unusual dynamic invocation or custom hosts can require `--plain` or explicit color.
- Interactive watch refresh, Q/Ctrl+C, and restoration were checked in a temporary ConPTY terminal; resizing and long-running child cancellation remain manual checks.

## Development

Run the parser checks and Pester suite from the repository:

```powershell
.\tests\run.ps1
.\tests\integration.ps1
```

Optional read-only provider comparisons are in `tests/live.ps1`; PTY/manual terminal checks are in `tests/terminal.ps1`. The suite runs under Windows PowerShell 5.1 and PowerShell 7.7.1. Byte-exact native pipelines are tested only on 7.4+.

See [architecture and validation](docs/dev/architecture.md) and [agent context](docs/agents/context.md). The wiki directory holds user documentation for possible future publication; it is not published. Development reports and `CHANGELOG.md` remain local and excluded from Git.
