<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# UnixPS Architecture

UnixPS is a PowerShell script module authored by Phoxy Fox. It implements missing shell and Windows inventory commands while leaving Microsoft Coreutils and Oh My Posh independently configured.

## Runtime

The manifest runs `private/session.ps1` in the caller's session before loading `UnixPS.psm1`. A temporary script-block bridge lets the module create and restore caller-owned aliases without PowerShell removing the restored aliases as part of module cleanup. The root module consumes and removes the temporary global variable immediately. It loads configuration/helpers/commands and exports only the eleven documented functions. Command files are enumerated directly through .NET and registered in deterministic order. Private startup phase timings remain in the module; they are not exported commands. No new external runtime dependency is installed or bundled.

The module version is authoritative; `version.txt` mirrors it in MAJOR.MINOR.PATCH form and the integration test checks synchronization. Current milestone version is 0.4.0.

All original code, documentation code examples, and AGENTS.md use GPL-3.0-or-later; original documentation prose uses CC-BY-4.0. Incorporated palettes/icons retain MIT notices. The manifest exposes the official GPL LicenseUri and scoped SPDX metadata. The local source archive builder in build/package.ps1 includes source, both official legal texts, scope and third-party notices, and retained upstream licenses while excluding generated binaries and independently installed dependencies. See [licensing and future WinGet packaging](licensing.md).

`commands/shell/` handles shell discovery and environment state. `commands/system/` retrieves Windows inventory. `commands/process/` implements process matching and periodic display. `commands/network/` remains reserved. `native/` contains the color-launcher and watch process-ownership sources; ignored `bin/.generated/` stores locally compiled color launchers. Watch compiles its helper in memory lazily, keyed by source to avoid stale types after an upgrade in the same host. No prebuilt executable is bundled. [Runtime/source packaging](distribution.md) keeps configuration outside versioned managed payloads and activation opt-in.

## Resolution

Configuration selects Unix or Native mode; the owner's default is Unix. `-ArgumentList Native` overrides the config for an import. Native mode leaves aliases unchanged; imports should retain `-NoClobber` to preserve preexisting functions. Unix mode retains native executable aliases but imports unconflicted UnixPS functions conventionally. Colliding caller functions are masked by module-qualified aliases, not overwritten. PowerShell 7 can suppress/reversibly restore colliding aliases, including type; PowerShell 5.1 retains the executable-style function alias for AllScope type because its alias-provider scope behavior cannot safely remove the global alias from the import bridge. Ordinary Get-Command -Module UnixPS now returns eleven on 7 and ten on 5.1; before this change it returned zero because same-name aliases were created before NoClobber completed importing the real functions. The exported table and module-qualified calls retain eleven. Native mode's built-in type alias and user conflicts can hide names normally. No Get-Command wrapper/patch is used. Full cmdlet names remain available; Constant/caller-local aliases can retain precedence.

Coreutils discovery validates PATH candidates before registration fallback. Native RegistryKey reads avoid a PowerShell provider/property pipeline for every installed program. ProductName still validates sibling executables; no observed install directory or multicall name is universal. Caller function/alias tables are snapshotted once during initialization and discarded afterward, avoiding repeated provider misses. No persistent discovery/config/theme cache is introduced. Each native alias targets an executable: color-capable commands use the native color launcher described below, and other commands stay direct. No PowerShell native wrapper, input rewriting, or competing ReadLine handler is introduced.

Alias records retain definitions, descriptions, options, and original module ownership. OnRemove restores installed aliases only while target/description/options still match, and suppressed aliases only while no replacement exists. Later user changes are preserved. Original module aliases are restored in their loaded owner; an unloaded owner is not resurrected. Failed initialization rolls back preceding changes. Default Unix mode affects script semantics too: use full cmdlet names or Native mode for PowerShell-style short-name arguments. See [performance](performance.md), [watch lifecycle](watch.md), and [distribution](distribution.md).

## Arguments and Errors

Unix command entry points deliberately use `$args` rather than PowerShell's named-parameter binder. `Read-UnixPSArguments` uses an ordinal dictionary for case-sensitive option spellings and canonical options per command. It supports combined short flags, attached/separate values, long values, termination, and stop-at-first-operand for `watch`. It does not perform Unix shell expansion. PowerShell tokenization happens first; decimal values attached to a flag need quoting, or a separating space.

The shared parser normalizes the exact long-option name `colour` to `color` before spec lookup, so both spellings share the existing value parser, validation, and last-option precedence. Specs, internal keys, config, and help remain canonical. Operands after termination, unrelated option values, and child arguments after stop-at-command are not rewritten. Native executables and their native launchers do not use this parser and retain upstream spellings.

`Invoke-UnixPSCommand` initializes status, catches implementation failures, sets `$LASTEXITCODE`, and writes an error record. Commands return success-stream strings, with JSON arrays as the machine format. Help and environment mutation are independent of hardware permissions. Errors do not silently substitute cached or fabricated data.

## Presentation

Configuration is read from `config.psd1` at module import. Configuration validates boolean fields and color modes. A centralized theme catalog resolves named profiles and explicit aliases to safe palette identifiers; semantic bindings are separate from exact upstream palette data and retained licenses. Default uses terminal ANSI slots and foreground 39; Catppuccin Mocha, Dracula, and Nord use upstream RGB colors. Removed identifiers produce migration errors without rewriting configuration. `StrictArguments` must remain true and `Icons` false because alternatives are unimplemented. Theme files are PowerShell data files, never executable customization scripts. Reload the module after changes. See [theme definitions and sources](themes.md).

Shared helpers implement binary sizes, percentages, clamped bars, trees, key/value labels, numeric alignment, terminal widths, demand-based column allocation/wrapping, ANSI, help, and JSON. The palettes are Default, Volcanic, Sakura, Classic, and Catppuccin Mocha; the owner's config selects Catppuccin. Warning and Numeric are separate roles with identical initial values.

Color precedence is JSON/plain, explicit command color, configured color. Auto requires an ANSI-capable terminal and terminal-bound command output. Public entry points pass InvocationInfo before private formatting creates additional pipelines. The shared context checks pipeline length, source AST ancestors for assignment/capture/redirection, and external callers for consumed output. Blank source lines are ignored; unknown source/capability stays conservative. NO_COLOR suppresses auto, while explicit always overrides it. Context is invocation-local, including nested watch children. No PSStyle.OutputRendering, terminal theme, or force-color environment settings are changed globally.

Coreutils source inspection and executable probes confirmed no native default-color enablement. A narrowly scoped Windows `.exe` launcher now adds implicit color policy for ls/grep and package-supplied dir/vdir, forwarding raw argument text and inherited byte handles through CreateProcessW. No PowerShell object pipeline is inserted. Explicit color options remain native; default color is terminal-sensitive, observes NO_COLOR/configured Never, and respects ls -f/--zero. Theme palettes are child-only defaults. Native mode does not compile or use these launchers. See [native color design](native-color.md) for build/runtime requirements, handle/argument guarantees, tests, and remaining limits.

## Hardware Data

Processor JSON retains per-socket provider values and adds address/data widths, enabled cores, clocks, SMBIOS cache sizes, socket designation, and WMI virtualization fields. Text uses lscpu-style summary labels without inferring threads-per-core or CPU feature flags. WMI virtualization false values can reflect OS/hypervisor visibility rather than absent hardware capability.

Storage matches optional Win32_Volume records to partition access paths. This supplies reported EFI filesystem/label metadata without mounting a partition or assuming FAT32 from its type. Default mountpoints exclude volume GUID paths; complete access paths/IDs remain in JSON. Missing optional metadata is left unknown and can produce verbose warnings. Supported output columns are documented; unavailable Linux columns are rejected.

PnP enumeration remains present-only. USB VID/PID and optional MI components identify composite interface records; default grouping requires a Windows-reported parent present in the same inventory. JSON/verbose/--all preserve interfaces. PCI BDF derives only from valid DEVPKEY_Device_BusNumber and DEVPKEY_Device_Address values: the latter's high word is device and low word is function. Text and JSON sort numerically by bus/device/function, with unknown addresses last and instance ID as a deterministic tie-breaker. No PCI segment, USB bus address, or serial topology is invented. Optional property failures leave addresses/parents unknown.

## Profile Lifecycle

Install and uninstall are independent scripts, with shared byte utilities in `private/profile.ps1`. The default target is the invoking host's current-user/current-host profile. `-ProfilePath` supports isolated fixtures or an explicit profile under the current user's home. Paths outside that home and reparse-point ancestors are rejected.

The installer preserves original bytes, detects UTF-8 or UTF-16 encoding, and appends a marked import block. It stores the exact appended bytes and checkout identity in an adjacent `.unixps.json` record. UTF-8 with or without BOM and UTF-16 little/big endian are supported; unsupported encodings are rejected. Invalid or unmanaged UnixPS blocks require manual review. Profile writes use a same-directory temporary file and atomic replacement on supported Windows filesystems.

Uninstall finds and removes only the recorded byte sequence, preserving unrelated edits and the original BOM/newline bytes. A newly created, otherwise empty profile is removed; directories are retained. Modified import blocks are not guessed or rewritten. Both scripts support `-WhatIf`. The record must remain available. Concurrent profile edits and power loss between profile/state writes are not transactionally coordinated; use a single installer process and review any interrupted operation.

The owner reports successful live installation under PowerShell 7.7.1, automatic import, working Oh My Posh, and an 814 ms total profile load in that earlier check. An observed startup conflict disappeared when the owner removed Inshellisense initialization; the internal cause is unverified. No installer correction is attributed to that incident. This pass edits no live profile or unrelated terminal configuration.

## Validation

`tests/run.ps1` parses PowerShell files before running Pester. The suite is compatible with the installed Pester 3.4.0 and uses isolated profile fixtures under `tests/.tmp-*`. Provider transformations use fixtures, including client-only CIM partition objects, so tests do not require privileged hardware access. Fixture cleanup verifies its absolute target stays within `tests` before recursive removal. The actual installed Coreutils is used for a text-pipeline coexistence test when available.

To validate under the available restricted 5.1 host without changing persistent execution policy:

```powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File tests/run.ps1
```

This is a process-only test invocation. The installer never changes execution policy. The expanded suite runs on 5.1 and 7.7.1; explicit try/catch assertions accommodate the installed Pester 3.4.0's incompatible Should Throw behavior under 7.7.1 without weakening exception checks. `tests/integration.ps1` uses isolated profiles and tests both modes, restoration, native arguments/status, version synchronization, and all 256 byte values through native aliases on 7.4+. `tests/live.ps1` compares current Windows providers. `tests/terminal.ps1` covers actual ConPTY colors/captures and watch refresh/cancellation/restoration. Resize, long-child cancellation, unusual host/capture behavior, and broader hardware configurations remain checks for subsequent work.

`tests/native-color.ps1` separately verifies the launcher against direct native execution, raw command lines, Unicode/spaced paths, argument boundaries, stderr/status, palettes, 1 MiB binary stdin/stdout, and actual 7.4+ byte pipelines. `tests/native-color-terminal.ps1` verifies automatic/explicit/disabled native colors in a real PTY plus clean captures, pipes, and redirection. Launcher build failure/rollback and numeric PCI sorting are covered by the regression suite.
