<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# UnixPS runtime package

UnixPS by Phoxy Fox supplies Windows-native Unix-compatible commands for PowerShell. This archive is a local distribution candidate, not a published WinGet release. Windows PowerShell 5.1 or PowerShell 7.7.1 is supported; use 7.4+ for native byte pipelines. Microsoft Coreutils is independently installed, not bundled.

This document is copied to the runtime archive root. The paths below are relative to that extracted root.

Install the extracted runtime payload without changing a profile:

```powershell
.\packaging\manage-package.ps1 -Action Install
```

Installation uses versioned packages under `$env:LOCALAPPDATA\UnixPS` and preserves a separate `config.psd1`. An explicit `-Root` selects another per-user data directory. For optional activation in the current PowerShell host:

```powershell
.\packaging\manage-package.ps1 -Action Activate
```

An upgrade uses Install from the new payload. Existing configuration bytes and profile contents are preserved. The stable activation script follows the selected version. Rollback selects the previous retained version; Recover restores a valid saved state after a pointer-update interruption. Deactivate removes the exact recorded block; Uninstall deactivates recorded profiles and removes managed versions while preserving user configuration. Close loaded UnixPS sessions before removing their version's files. These operations accept -WhatIf and isolated -Root/-ProfilePath arguments.

Every command supports --help. Read .github/wiki/Commands.md for commands, docs/dev/themes.md for themes, and licenses/README.md for licensing scope inside the extracted payload. All original code and AGENTS.md are GPL-3.0-or-later; original documentation prose is CC-BY-4.0; third-party palette/icon terms and notices remain original. Both official licenses, required notices, native launcher source, and its PowerShell compilation logic are included. No external runtime/compiler/package is redistributed. Shell activation is optional and never changes terminal, Oh My Posh, or execution-policy settings.
