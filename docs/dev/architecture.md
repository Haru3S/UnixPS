# UnixPS Architecture

UnixPS is a PowerShell script module authored by Phoxy Fox. It implements missing shell and Windows inventory commands while leaving Microsoft Coreutils and Oh My Posh independently configured.

## Runtime

`UnixPS.psm1` loads configuration and private helpers, then command scripts. The manifest exports only the eleven documented entry points. Runtime requirements are Windows PowerShell 5.1 or PowerShell on Windows, .NET, and built-in Windows modules. Hardware commands require the relevant provider and permissions; import and help do not query providers. No dependencies are installed or bundled.

`commands/shell/` handles shell discovery and environment state. `commands/system/` retrieves Windows inventory. `commands/process/` implements process matching and periodic display. `commands/network/` and `bin/` are reserved directories with no implementations or bundled executables.

## Resolution

The module exports functions without aliases or global mutations. Installation uses `Import-Module -NoClobber -DisableNameChecking`. Aliases retain their existing priority, so the Unix-style `type` entry point is invoked as `UnixPS\type`. A normal import without `-NoClobber` can shadow existing functions; documentation consistently recommends the safer import form. No prompt definition, PSReadLine hook, PATH, execution policy, or Coreutils environment setting is changed.

Coreutils' local integration template rewrites interactive command ASTs to installed `.cmd` launchers after PSReadLine reads input, preserving its quoting and globbing strategy. This is separate from script command resolution. In scripts, explicitly invoke the installed Coreutils executable or launcher as appropriate. UnixPS does not intercept its commands, replace aliases, or translate its native pipeline data.

## Arguments and Errors

Unix command entry points deliberately use `$args` rather than PowerShell's named-parameter binder. `Read-UnixPSArguments` uses an ordinal dictionary for case-sensitive option spellings and canonical options per command. It supports combined short flags, attached/separate values, long values, termination, and stop-at-first-operand for `watch`. It does not perform Unix shell expansion. PowerShell tokenization happens first; decimal values attached to a flag need quoting, or a separating space.

`Invoke-UnixPSCommand` initializes status, catches implementation failures, sets `$LASTEXITCODE`, and writes an error record. Commands return success-stream strings, with JSON arrays as the machine format. Help and environment mutation are independent of hardware permissions. Errors do not silently substitute cached or fabricated data.

## Presentation

Configuration is read from `config.psd1` at module import. Theme names are restricted to local basenames. Configuration validates boolean fields, color modes, and required six-digit semantic palette values. `StrictArguments` must remain true and `Icons` false because alternatives are unimplemented. Theme files are PowerShell data files, never executable customization scripts. Reload the module after changes.

Shared helpers implement binary sizes, percentages, clamped utilization bars, tree branches, key/value layouts, numeric alignment, terminal widths, truncation, ANSI style selection, help, and JSON serialization. The palettes are Default, Volcanic, Sakura, Classic, and Catppuccin Mocha. Warning and Numeric are separate semantic keys with identical initial values.

Color precedence is JSON/plain, then explicit command color, then configured color. Auto is deliberately plain because console redirection cannot distinguish all PowerShell capture and pipeline cases. `NO_COLOR` is respected in automatic mode; explicitly forced color overrides it. No global terminal state is changed by ordinary information commands. Automatic style detection and full terminal-cell width are future work.

## Profile Lifecycle

Install and uninstall are independent scripts, with shared byte utilities in `private/profile.ps1`. The default target is the invoking host's current-user/current-host profile. `-ProfilePath` supports isolated fixtures or an explicit profile under the current user's home. Paths outside that home and reparse-point ancestors are rejected.

The installer preserves original bytes, detects UTF-8 or UTF-16 encoding, and appends a marked import block. It stores the exact appended bytes and checkout identity in an adjacent `.unixps.json` record. UTF-8 with or without BOM and UTF-16 little/big endian are supported; unsupported encodings are rejected. Invalid or unmanaged UnixPS blocks require manual review. Profile writes use a same-directory temporary file and atomic replacement on supported Windows filesystems.

Uninstall finds and removes only the recorded byte sequence, preserving unrelated edits and the original BOM/newline bytes. A newly created, otherwise empty profile is removed; directories are retained. Modified import blocks are not guessed or rewritten. Both scripts support `-WhatIf`. The record must remain available. Concurrent profile edits and power loss between profile/state writes are not transactionally coordinated; use a single installer process and review any interrupted operation.

No live installation has been run. Owner review is required before running either script against a live profile, as stated in the initial request.

## Validation

`tests/run.ps1` parses PowerShell files before running Pester. The suite is compatible with the installed Pester 3.4.0 and uses isolated profile fixtures under `tests/.tmp-*`. Provider transformations use fixtures, including client-only CIM partition objects, so tests do not require privileged hardware access. Fixture cleanup verifies its absolute target stays within `tests` before recursive removal. The actual installed Coreutils is used for a text-pipeline coexistence test when available.

To validate under the available restricted 5.1 host without changing persistent execution policy:

```powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File tests/run.ps1
```

This is a process-only test invocation. The installer itself never changes execution policy. An unrestricted Windows terminal should additionally validate real memory/pagefile values, multi-socket topology, storage associations, present PnP records, interactive resize/cancellation/restoration, PowerShell 7.4+ byte pipelines, and the user's actual Coreutils/Oh My Posh/inshellisense startup order.
