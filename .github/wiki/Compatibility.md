<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Compatibility

The validated foundation is Windows x64 with Windows PowerShell 5.1 and PowerShell 7.7.1. Compatibility declarations are not qualification of every Windows edition, console, architecture, driver or storage configuration. No Linux emulation, shell replacement or complete POSIX compatibility is provided.

| Area | Established behavior and limits |
| --- | --- |
| Native pipelines | 7.4+ preserves supported native-to-native byte streams. 5.1 object/text pipelines cannot guarantee arbitrary bytes; launcher handle forwarding is separately tested on both. |
| Module discovery | Twelve exports; ordinary Unix-mode Get-Command discovery returns twelve on 7 and eleven on 5.1 because of the AllScope type alias bridge. Module-qualified invocation retains all commands. |
| Arguments | PowerShell tokenization comes first. Quote regexes, comma-separated column lists and decimal attached flags. No Unix shell expansion or arbitrary shell command-string evaluation is added. |
| Environment | Process environment only; Windows names are case-insensitive. Empty values are rejected for 5.1 portability. |
| Hardware | CIM/Storage/PnpDevice/DXGI values depend on permissions, firmware and drivers. Missing data is not inferred from model names. |
| sysinfo | Safe explicit projection; GPU shared limit differs from dedicated memory, installed RAM differs from usable. Complex storage/RAID/Storage Spaces/multi-adapter/remote environments need broader qualification. |
| Privacy | sysinfo omits unnecessary raw identifiers; optional mount folders and firmware strings can still contain personal text. Other inventory JSON/verbose commands deliberately retain raw Windows identifiers. |
| Clipboard | Built-in API depends on interactive session availability. Failure is reported; clipboard use is opt-in. |
| watch | Direct native executables use owned jobs and Q/Ctrl+C cancellation. Caller-session script blocks/functions/scripts remain synchronous; blocked blocks cannot poll Q/resize. Text capture merges stderr and is not byte transport. |
| Terminal | ANSI/custom-host detection is conservative. Character-based layout can misalign wide/combining glyphs. Forced host termination can prevent terminal restoration. |
| Distribution | Unsigned ZIPs and per-user lifecycle tools; verified-release bootstrap is prepared, with hosted release availability pending. No production MSI, Apps & Features integration, signing, or WinGet release. x86/ARM64 remain unqualified. |

Native Windows and Coreutils implementations can differ from GNU/Linux permissions, symlinks, device files and options. Use documented options and full PowerShell cmdlet names when needed. No runtime testing dependency is installed. See [Troubleshooting](https://github.com/Haru3S/UnixPS/wiki/Troubleshooting) and the [Developer Guide](https://github.com/Haru3S/UnixPS/wiki/Developer-Guide) for reproducible validation.
