<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Troubleshooting

## Release installation

The remote installer requires a published bootstrap and compatible stable release assets. Before the first release, use the repository/local archive method. Missing releases/assets, malformed metadata, checksum failures, API rate limits and network errors stop installation; there is no snapshot fallback. Retry transient network/rate-limit errors later. For checksum/inventory failures, retain the release identity for investigation and do not disable verification.

Missing Coreutils requires a separate installation decision; WinGet may elevate. Use [Getting Started](https://github.com/Haru3S/UnixPS/wiki/Getting-Started) for manual dependency guidance. `-NonInteractive` refuses missing dependencies instead of prompting.

An installed newer version is not downgraded automatically. Invalid state requires explicit Recover from a valid saved pointer. If activation fails after runtime installation, inspect the profile's existing managed record and retry Activate, or rerun with `-NoActivate`; overall success is not reported. Repository-managed activation must be removed with the original checkout's uninstall script before switching installation roots. See [bootstrap recovery and security](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/bootstrap.md).

## Import or discovery

Confirm the manifest exists and import with NoClobber/DisableNameChecking. Review the host's existing execution policy if scripts are blocked; UnixPS does not change policy. For configuration errors, fix the named field and reload. Removed theme names require explicit migration, without an automatic rewrite.

```powershell
Get-Module UnixPS
Get-Command -Module UnixPS
(Get-Module UnixPS).ExportedCommands.Keys
UnixPS\type -a type
```

Eleven ordinary discoveries on 5.1 are expected because of type; twelve exports remain. Caller aliases/functions can hide additional names. Use module-qualified invocation and full cmdlet names. Remove-Module restores only aliases still owned by the imported load, preserving later edits.

## Coreutils or color

Install Microsoft Coreutils independently and confirm its executables are available through PATH or registration. A generic Git ls.exe is not adopted as Microsoft Coreutils. If native launcher compilation is unavailable, use Native mode or an explicit executable path. No compiler download is attempted.

Automatic color is intentionally absent in captures, pipes, redirection, JSON/plain, NO_COLOR and unsupported terminals. Test explicit --color=always and inspect TERM if debugging; Coreutils can suppress color under TERM=dumb. Do not change global terminal rendering preferences to compensate. Theme changes require reload. See [Coreutils integration](https://github.com/Haru3S/UnixPS/wiki/Coreutils).

## Hardware and clipboard

Unknown sysinfo values indicate missing provider/driver/firmware data, not zero capacity. --full does not enable partitions. Use --partitions explicitly; missing verified associations are intentionally unavailable. Keep installed/usable RAM and dedicated/shared GPU values distinct. Hardware commands may be restricted even when import/help work.

--copy requires an available clipboard session. On failure, redirect a plain or JSON report to a local file instead:

```powershell
sysinfo --plain > specifications.txt
sysinfo --full --json > specifications.json
```

Review mount paths and raw inventory output before sharing. sysinfo minimizes identifiers; other commands are not equivalent privacy-filtered reports.

## watch and lifecycle

Use -n 0.5 or quoted '-n0.5'; PowerShell parses bare decimal attached flags differently. Noninteractive watch requires --count. Q/Ctrl+C can cancel direct native snapshots; blocked script blocks have the documented polling limitation. Use finite counts for unattended calls and avoid force-closing the host during full-screen display.

For profile problems, retain the adjacent installation record and inspect the exact marked block. Edited/unrecognized state is refused rather than guessed. Use -WhatIf before lifecycle operations. Recover requires a valid retained state/version; it is not an arbitrary file repair tool. Close sessions holding managed files before removal. Preserve external configuration during any manual recovery. See [distribution recovery](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/distribution.md).
