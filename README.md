# UnixPS

UnixPS is a Windows-native Unix command compatibility layer for PowerShell by Phoxy Fox. It supplements Microsoft Coreutils with missing utilities, Windows system information, and shared terminal formatting.

## Features

- Shell command discovery and process environment variables.
- Windows memory, processor, storage, USB, and PCI information.
- Process matching and periodic command output.
- Terminal-inherited colors and upstream Catppuccin Mocha, Dracula, and Nord palettes.
- Plain text and JSON output for information commands.
- Reversible installation for the current user.
- Configurable Unix and Native command precedence.

## Requirements

Windows and PowerShell 5.1 or newer. PowerShell 7.4+ is required for native byte-stream preservation. Unix mode's native color launchers use the installed Windows .NET Framework compiler/runtime and a writable local cache; no compiler or package is downloaded. Hardware commands use built-in CIM, Storage, and PnpDevice providers; access depends on Windows permissions. Unix mode discovers installed Microsoft Coreutils executables through PATH or installation registration. Oh My Posh remains independently configured.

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

Coreutils aliases target executables, preserving PowerShell's native argument handling, exit codes, and supported byte pipelines. Color-capable commands use a small native launcher; other commands stay direct. No PowerShell wrapper functions, PSReadLine hook, PATH modification, or input rewriting is added. A multicall command is not required.

Commands support `--help`. Information commands support `--json`, `--plain`, `--color=auto|always|never`, and `--verbose`. `watch`, `export`, and `unset` have their own options. See the [command guide](.github/wiki/Commands.md) for supported arguments and Windows differences.

For UnixPS-owned commands that support `--color`, `--colour` is an equivalent alias, including `--colour=always` and `--colour never`. Configuration and help retain the canonical `color` spelling. Native executable arguments keep their upstream spelling and behavior.

## Appearance

Edit [config.psd1](config.psd1), then reload the module:

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -Force -NoClobber -DisableNameChecking
```

Available themes are `Default`, `Catppuccin Mocha`, `Dracula`, and `Nord`. Default inherits the terminal's ANSI palette and default foreground. The owner's `Catppuccin` configuration remains an alias for Catppuccin Mocha. Palettes use exact upstream colors with retained attribution and licenses; semantic role bindings are separate. No terminal background, Windows Terminal setting, or Oh My Posh configuration is changed.

`Volcanic` and `Sakura` have been removed; select a supported theme explicitly. Import reports migration guidance without rewriting configuration. `Classic` remains a deprecated alias for Default with a warning about the changed appearance. See [theme sources, migration, and extension](docs/dev/themes.md).

UnixPS automatically colors direct output in a supported interactive terminal. Captures, pipes, redirection, plain output, and JSON remain uncolored. `NO_COLOR` suppresses automatic color. `--color=always` forces styling, `--color=never` disables it, and JSON/plain take precedence. Human tables share available width and wrap long values. Set `Appearance.Unicode = $false` for ASCII trees and bars.

In Unix mode, `ls -lah` and native `grep` color terminal output automatically. Native `.exe` launchers add a default color option and forward the original argument text and standard handles to Coreutils. Explicit `--color=auto`, `--color=always`, and `--color=never` are left to the utility. Captures, pipes, redirection, `NO_COLOR`, and `Appearance.Color = 'Never'` suppress implicit colors. Even configured `Always` stays terminal-sensitive for native defaults; use explicit `--color=always` to force color into a pipe.

Launchers supply theme-derived `LS_COLORS`/`GREP_COLORS` only in the child when no existing palette is set. Native mode and direct executable paths keep their original behavior. The first Unix-mode import builds launchers into ignored `bin/.generated/`; later imports reuse them. This adds one .NET process per wrapped invocation. Missing build support fails clearly instead of silently switching to a PowerShell wrapper. Coreutils can still suppress explicit colors for `TERM=dumb`. See [native color interoperability](docs/dev/native-color.md) for limits and validation.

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
- USB output groups composite interfaces only when Windows reports a present parent. PCI output sorts by numeric bus/device/function, followed by unknown addresses. PCI segment remains unknown; missing addresses are never inferred.
- Automatic-color detection covers ordinary calls, assignments, pipelines, redirection, and consumed caller functions. Unusual dynamic invocation or custom hosts can require `--plain` or explicit color.
- Interactive watch refresh, Q/Ctrl+C, and restoration were checked in a temporary ConPTY terminal; resizing and long-running child cancellation remain manual checks.

## Development

Run the parser checks and Pester suite from the repository:

```powershell
.\tests\run.ps1
.\tests\integration.ps1
.\tests\native-color.ps1
```

Optional read-only provider comparisons are in `tests/live.ps1`; PTY/manual terminal checks are in `tests/terminal.ps1` and `tests/native-color-terminal.ps1`. The suite runs under Windows PowerShell 5.1 and PowerShell 7.7.1. Byte-exact host pipelines are tested only on 7.4+; launcher handle forwarding is also tested independently on both hosts.

See [architecture and validation](docs/dev/architecture.md) and [agent context](docs/agents/context.md). The wiki directory holds user documentation for possible future publication; it is not published. Development reports and `CHANGELOG.md` remain local and excluded from Git.
