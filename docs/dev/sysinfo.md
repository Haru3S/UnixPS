<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Hardware specification reporting

`sysinfo` is a small hardware report, independent of Fastfetch/Neofetch and restricted to CPU, GPU, RAM, motherboard, and physical storage. It adds no logo, OS identity, account, hostname, network, shell, or uptime information.

```powershell
sysinfo
sysinfo --full --partitions --copy
sysinfo --full --no-partitions --json
```

The public entry point parses arguments through the shared parser. Helpers in `private/sysinfo.ps1` are loaded on first report invocation; `--help` and invalid arguments perform no discovery. Hardware is queried afresh for each report, with no persistent cache. The DXGI interop source compiles in memory only on first report use and is keyed by its SHA-256 source hash. Neither native compilation nor hardware enumeration occurs during module import. Existing CIM/property and presentation helpers are reused; formatted `lscpu`, `free`, and `lsblk` output is never parsed.

## Providers and units

| Category | Provider | Interpretation |
| --- | --- | --- |
| CPU | `Win32_Processor` | Per-socket names; full output adds architecture, core/logical counts and reported maximum MHz. Not a live frequency measurement or inferred instruction-set list. |
| GPU | DXGI `IDXGIFactory1::EnumAdapters1` / `IDXGIAdapter1::GetDesc1` | Driver-reported model and native-width dedicated video, dedicated system, and shared system memory fields. Software adapters are omitted. |
| RAM | `Win32_PhysicalMemory`, `Win32_OperatingSystem.TotalVisibleMemorySize` | Installed module capacity versus OS-visible usable capacity; no OS identity is retained. |
| Motherboard | `Win32_BaseBoard` | Manufacturer/product only; missing and common OEM placeholder products are omitted. |
| Physical storage | `Get-PhysicalDisk` | Reported physical capacity/media, and full model/bus; no model-name inference. |
| Optional partitions | `Get-Disk`, `Get-Partition`, `Get-Volume`, optional `Win32_Volume` | Partitions are associated only through a unique exact physical/OS disk UniqueId plus equal capacity. DeviceId is never assumed to be DiskNumber. Volume fallback requires an exact access-path match. |

GPU values follow Microsoft's [DXGI_ADAPTER_DESC1](https://learn.microsoft.com/en-us/windows/win32/api/dxgi/ns-dxgi-dxgi_adapter_desc1) definition. Dedicated video memory, dedicated system memory, and the shared-memory limit are separate values, never added together or classified as discrete/integrated by guesswork. Native-width fields preserve values above 4 GiB; `Win32_VideoController.AdapterRAM` is not used for memory. If DXGI is unavailable, CIM supplies names and memory remains null. DXGI factories/adapters are released after each query; adapter LUIDs and vendor/device identifiers remain private interop fields.

RAM uses SMBIOS memory-type values, with legacy MemoryType fallback only when SMBIOS type is unspecified. ConfiguredClockSpeed/Speed map to the SMBIOS Type 17 configured/rated transfer fields. They are labeled **MT/s**, without doubling; [SMBIOS 3.8 section 7.18.4](https://www.dmtf.org/sites/default/files/standards/documents/DSP0134_3.8.0.pdf) explains the historical MHz naming retained in [WMI](https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-physicalmemory). Zero/sentinel rates and unknown type codes remain unknown; 65535 indicates an extended value unavailable through these properties. Configured speed is preferred, with rated speed explicitly labeled only in full module output. Firmware inaccuracies cannot be corrected by model-name inference. Installed totals are unavailable if any reported module lacks capacity. Full output groups matching module specifications; soldered memory records are not evidence of removable slots.

RAM/GPU sizes use binary GiB/MiB; physical disk/partition sizes use decimal GB/TB. JSON retains integer bytes. CPU clocks use MHz, RAM transfer rates MT/s. Default storage groups equal capacities and media types, without assuming RAID topology.

## Schema, presentation and privacy

JSON is one object with `CPU`, `GPU`, `RAM`, `Motherboard`, and `Storage`. CPU/GPU/motherboard/storage are arrays even for one or zero devices. RAM always includes installed/usable bytes, observed type names and configured transfer rates. Full output adds per-module records and extended CPU/GPU/storage fields. Partitions are independent of full; no partition properties or disk association queries occur by default. When requested, null partitions mean unavailable mapping/provider data; an empty array means a verified disk returned no partitions. Storage Index is a report-local ordinal; DiskNumber appears only with a verified association.

The shared parser supports canonical boolean negation specifications (`!partitions`), making the last `--partitions` or `--no-partitions` flag win. Both color spellings normalize through the existing parser. JSON/plain override styling; automatic styling respects capture, pipes, redirection, NO_COLOR and theme configuration. Text rows use existing semantic Primary/Secondary roles.

`--copy` calls the built-in clipboard API with the selected plain report or exact JSON representation, then prints the report normally. Clipboard failure returns status 2 with a generic actionable error. No live clipboard changes are required by the tests: deterministic fixtures exercise the actual wrapper with a mocked Set-Clipboard boundary. Clipboard availability remains host/session dependent.

Only explicit projections are serialized. Serial numbers, UUIDs, product keys, CPU IDs, PnP IDs, hardware UniqueIds, volume GUIDs, labels, account and network fields are excluded. Disk UniqueIds and volume access paths are used transiently to establish associations. Text control characters are removed from provider strings. Optional mount points contain local drive-letter paths only; custom folder paths can contain personal names, so review partition reports before sharing. This is data minimization, not a guarantee against identifying text supplied in firmware model strings.

## Limits and validation

Windows permissions, unavailable providers, drivers and firmware determine coverage. Individual provider failures retain the other categories and produce unknown/omitted fields rather than fabricated data; verbose diagnostics avoid raw identifying exception text. Storage Spaces, RAID, dynamic disks, remote sessions, unusual adapters, older SMBIOS and additional hardware need broader qualification. A physical disk without a unique one-to-one OS disk association intentionally has no guessed partitions. No universal GPU topology or total VRAM inference is made.

`tests/Sysinfo.Tests.ps1` covers multiple devices, >4 GiB GPU memory, separate shared limits, nulls, OEM placeholders, flag composition, provider privacy, copy behavior, both color spellings and clean capture. Test-local provider signatures accommodate Pester 3's inability to proxy Storage's generated enum types. `tests/sysinfo-live.ps1` compares the safe projection against live providers; `-Terminal` additionally checks all four themes, NO_COLOR, explicit color, capture, pipes and redirection in a real console. It never changes the live clipboard, profiles or terminal configuration.
