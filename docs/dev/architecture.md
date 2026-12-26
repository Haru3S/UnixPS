# UnixPS Architecture

UnixPS is a PowerShell script module authored by Phoxy Fox. It implements missing shell and Windows inventory commands while leaving Microsoft Coreutils and Oh My Posh independently configured.

## Runtime

The manifest runs `private/session.ps1` in the caller's session before loading `UnixPS.psm1`. A temporary script-block bridge lets the module create and restore caller-owned aliases without PowerShell removing the restored aliases as part of module cleanup. The root module consumes and removes the temporary global variable immediately. It loads configuration/helpers/commands and exports only the eleven documented functions. No new runtime dependency is installed or bundled.

The module version is authoritative; `version.txt` mirrors it in MAJOR.MINOR.PATCH form and the integration test checks synchronization. Current version is 0.2.0.

`commands/shell/` handles shell discovery and environment state. `commands/system/` retrieves Windows inventory. `commands/process/` implements process matching and periodic display. `commands/network/` and `bin/` are reserved directories with no implementations or bundled executables.

## Resolution

Configuration selects Unix or Native mode; the owner's default is Unix. `-ArgumentList Native` overrides the config for an import. Native mode leaves aliases unchanged; imports should retain `-NoClobber` to preserve preexisting functions. Unix mode creates runspace-global aliases to module-qualified UnixPS functions and native Coreutils executable paths. This explicitly includes type. Full cmdlet names remain available, and functions are masked rather than replaced. Caller-local or Constant aliases can retain precedence; ReadOnly aliases are replaced with Force and their original options recorded.

Coreutils discovery checks PATH ls.exe candidates and registered install locations, then verifies executable ProductName metadata before adopting sibling Coreutils executables. No observed install directory or multicall name is a universal requirement. Each alias targets a native executable, allowing PowerShell to retain its native argument and stream path. No input rewriting, wrapper function, or competing ReadLine handler is introduced. The owner's standard AcceptLine handler is compatible with this approach.

Alias records retain definitions, descriptions, options, and original module ownership. OnRemove restores only records whose current target/description/options still match this load. Later user edits/removal are preserved. Original module aliases are restored in that module's context if it remains loaded; an unloaded owner is not resurrected. Partially failed initialization rolls back changes. Default Unix mode affects script semantics too: use full cmdlet names or Native mode for PowerShell-style short-name arguments.

## Arguments and Errors

Unix command entry points deliberately use `$args` rather than PowerShell's named-parameter binder. `Read-UnixPSArguments` uses an ordinal dictionary for case-sensitive option spellings and canonical options per command. It supports combined short flags, attached/separate values, long values, termination, and stop-at-first-operand for `watch`. It does not perform Unix shell expansion. PowerShell tokenization happens first; decimal values attached to a flag need quoting, or a separating space.

`Invoke-UnixPSCommand` initializes status, catches implementation failures, sets `$LASTEXITCODE`, and writes an error record. Commands return success-stream strings, with JSON arrays as the machine format. Help and environment mutation are independent of hardware permissions. Errors do not silently substitute cached or fabricated data.

## Presentation

Configuration is read from `config.psd1` at module import. Theme names are restricted to local basenames. Configuration validates boolean fields, color modes, and required six-digit semantic palette values. `StrictArguments` must remain true and `Icons` false because alternatives are unimplemented. Theme files are PowerShell data files, never executable customization scripts. Reload the module after changes.

Shared helpers implement binary sizes, percentages, clamped bars, trees, key/value labels, numeric alignment, terminal widths, demand-based column allocation/wrapping, ANSI, help, and JSON. The palettes are Default, Volcanic, Sakura, Classic, and Catppuccin Mocha; the owner's config selects Catppuccin. Warning and Numeric are separate roles with identical initial values.

Color precedence is JSON/plain, explicit command color, configured color. Auto requires an ANSI-capable terminal and terminal-bound command output. Public entry points pass InvocationInfo before private formatting creates additional pipelines. The shared context checks pipeline length, source AST ancestors for assignment/capture/redirection, and external callers for consumed output. Blank source lines are ignored; unknown source/capability stays conservative. NO_COLOR suppresses auto, while explicit always overrides it. Context is invocation-local, including nested watch children. No PSStyle.OutputRendering, terminal theme, or force-color environment settings are changed globally.

Coreutils colors remain native: source inspection and executable tests establish that LS_COLORS is a palette, not an enable flag. Native ls needs --color=auto; its TERM compatibility check can suppress forced colors too. No attempt is made to inject default arguments through a wrapper at the cost of native byte pipelines. General dynamic invocation and full terminal-cell width remain limitations.

## Hardware Data

Processor JSON retains per-socket provider values and adds address/data widths, enabled cores, clocks, SMBIOS cache sizes, socket designation, and WMI virtualization fields. Text uses lscpu-style summary labels without inferring threads-per-core or CPU feature flags. WMI virtualization false values can reflect OS/hypervisor visibility rather than absent hardware capability.

Storage matches optional Win32_Volume records to partition access paths. This supplies reported EFI filesystem/label metadata without mounting a partition or assuming FAT32 from its type. Default mountpoints exclude volume GUID paths; complete access paths/IDs remain in JSON. Missing optional metadata is left unknown and can produce verbose warnings. Supported output columns are documented; unavailable Linux columns are rejected.

PnP enumeration remains present-only. USB VID/PID and optional MI components identify composite interface records; default grouping requires a Windows-reported parent present in the same inventory. JSON/verbose/--all preserve interfaces. PCI BDF derives only from valid DEVPKEY_Device_BusNumber and DEVPKEY_Device_Address values: the latter's high word is device and low word is function. No PCI segment, USB bus address, or serial topology is invented. Optional property failures leave addresses/parents unknown.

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
