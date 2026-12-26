# UnixPS Context

UnixPS supplements Microsoft Coreutils with Windows-native PowerShell utilities. Author: **Phoxy Fox**. The initial foundation is implemented. No live installation or profile edits have been performed; owner review and approval are required before installation. Personal use is the current scope.

## Decisions

- Preserve aliases, Coreutils command rewriting, and Oh My Posh. No PSReadLine hooks.
- PowerShell 5.1 is the available validation host; Coreutils integration requires 7.4+.
- No runtime dependencies beyond Windows PowerShell/.NET and built-in Windows providers.
- Use real Windows data and explicitly reject unsupported Unix options.
- Reports and CHANGELOG.md are local and ignored by Git.
- Import using NoClobber and DisableNameChecking. Use UnixPS\type to bypass the preserved Get-Content alias.
- Default, Volcanic, Sakura, Classic, and owner-requested Catppuccin Mocha are centralized semantic palettes. Default remains the configured default.
- Color auto deliberately stays plain because PowerShell pipeline/capture detection is incomplete. Explicit always enables truecolor; JSON/plain override color and explicit always overrides NO_COLOR.
- No runtime dependency installation, compiled binaries, native command wrappers, networking changes, telemetry, publication, or remote operations.

## Environment

Windows 11 Home, x64, build 26300.10251, display version 26H2. CIM confirms the caption; legacy registry ProductName says Windows 10 Home. Tool host is Windows PowerShell 5.1.26100.10248. A usable PowerShell 7 executable was not located in searched paths; other locations remain unverified. Pester 3.4.0 and PSReadLine 2.0.0 are available.

Coreutils 2026.9.3 has 80 applets at C:\Program Files\coreutils but is absent from the tool process PATH. All preliminary file/text utilities and uptime exist. The local template rewrites interactive input after PSReadLine; supported integration requires PowerShell 7.4+. Oh My Posh 29.26.0 and Git for Windows utilities are installed. The inspected Windows PowerShell current-host profile initializes Oh My Posh and inshellisense, with no Coreutils snippet, and remains unchanged.

Restricted-process CIM access is denied, but authorized read-only validation outside that process succeeded. Hardware: AMD Ryzen 5 7520U, four cores/eight logical processors, one 512110190592-byte Micron disk, eight present USB PnP records and 28 PCI records at discovery. No context file existed before this initialization.

## Architecture and Status

The manifest exports eleven commands: which, type, export, unset, free, lscpu, lsblk, lsusb, lspci, pgrep, watch. `UnixPS.psm1` loads configuration/private helpers and command scripts. `$args` entry points use a case-sensitive Unix option parser with combined flags, value arguments, termination, and stop-at-command parsing for watch. Runtime providers are built-in CIM, Storage, and PnpDevice modules.

Information commands emit strings or UnixPS-specific JSON arrays, with raw byte counts in JSON. Shared formatting handles tables, stacked narrow output, trees, key/value layouts, units, percentages, bars, ANSI, ASCII fallback, help, and error records. Config validates booleans, theme roles, and color modes. Icons and permissive argument parsing are unsupported and rejected. Reload after config edits.

Install/uninstall support WhatIf and isolated ProfilePath targets under the current user's home. They preserve original UTF-8/UTF-16 bytes and unrelated edits using a recorded import block and adjacent .unixps.json file. Linked paths, unsupported encodings, and edited blocks are rejected. Profile replacement is atomic; state/profile writes are not a multi-file transaction. The installation record must remain available.

## Validation

`tests/run.ps1` parses PowerShell files and runs Pester. Final validation passed all 52 tests, with zero failures or skips, and parsed all 25 PowerShell source/data files. Coverage includes import/unload, aliases, prompt/input-handler preservation, parsing, environment state, mocked providers, JSON, color, ASCII/widths, errors/status, finite watch, native text pipelines, and isolated profile restoration. Cleanup verifies absolute fixture targets stay inside tests. Git ignore/attribute checks passed; no test fixtures remained.

`tests/live.ps1` passed read-only comparisons of memory/pagefile accounting, CPU topology, disk sizes/partition counts, and present USB/PCI records against actual Windows providers outside the restricted process. It does not install the module or modify profiles.

## Limits and Outstanding Work

- Only the subsets in the command guide are implemented; unsupported flags are errors. JSON is not an upstream schema.
- Environment mutations affect the process, not PowerShell variables/functions or persistent user/machine settings. Empty values are rejected for 5.1 compatibility.
- Memory/pagefile data is Windows-native; no Linux cache/buffer/swap fields. Processor data is per socket without inferred NUMA/cache/affinity topology.
- Storage uses Windows disk/partition-number labels and full IDs in JSON. Dynamic disks, partitionless volumes, and complex storage layouts need broader validation. PnP instances are not raw descriptors or PCI bus topology.
- pgrep uses timeout-bounded .NET regex, excludes its host, and cannot evaluate inaccessible full command lines.
- Watch invokes literal commands/script blocks. Use -n 0.5 or quoted '-n0.5' because PowerShell tokenizes attached decimals. Noninteractive use requires --count. Q polling waits for command completion and refresh; direct fullscreen invocation is required because expression capture is not reliably detectable.
- Interactive resize/Q/Ctrl+C/restoration and actual ANSI rendering remain manual validation items. Widths count characters rather than terminal cells.
- Validate PowerShell 7.4+ behavior, Coreutils interactive rewriting, byte-exact native pipelines, and actual Oh My Posh/inshellisense coexistence in the owner's terminal. Only 5.1 and a native text pipeline were executed here.
- Additional shell/process/network commands are deferred. Reuse existing uptime; investigate Windows identity/session and NetTCPIP/NetAdapter/Resolve-DnsName APIs before implementing wrappers. No destructive process/network tests.
- Live installation awaits owner approval. No Git history or remote changes were made.

## References

- [README](../../README.md): import, installation/removal, themes, overview.
- [Command guide](../../.github/wiki/Commands.md): accepted options, schemas, Windows semantics, status.
- [Architecture](../dev/architecture.md): runtime, configuration, profile lifecycle, tests.
- Local reports: docs/reports/environment.md, research.md, implementation.md, validation.md, coreutils-help.md.
