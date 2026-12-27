<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Commands

UnixPS uses PowerShell syntax with a subset of conventional Unix options. Flags are case sensitive. Combined flags such as `pgrep -ilx` work. Value options support `--name=value`, `--name value`, and attached short values. `--` ends UnixPS option parsing. Quote arguments containing spaces, regular expressions, or PowerShell metacharacters.

All commands provide `--help`. Unknown options and extra operands are errors. Information commands also accept `--json`, `--plain`, `--color=auto|always|never`, and `--verbose`. JSON takes precedence over text formatting. Inventory commands return arrays, including for a single result; `sysinfo` returns one categorized object with device arrays. Numeric memory and storage values in JSON are bytes.

UnixPS-owned commands accept `--colour` as an alias wherever `--color` is supported. Both `--colour=WHEN` and `--colour WHEN` normalize to the canonical `color` option, with identical validation and output. Mixed spellings use the ordinary last-option precedence. Help, examples, and configuration keep `color` canonical. This alias does not add color support to export/unset/watch or change native executable arguments; native spellings follow the utility's upstream interface.

## Syntax and examples

Brackets in syntax descriptions below mean optional arguments; do not type the brackets. Commands use PowerShell tokenization, not a Unix shell. Replace example paths/patterns as needed.

| Command syntax | Copyable example |
| --- | --- |
| which [-a] COMMAND ... | `which -a powershell.exe` |
| UnixPS\type [-a] [-t or -p] NAME ... | `UnixPS\type -a ls` |
| export [NAME=VALUE ...] or export -p | `export 'EDITOR=notepad'` |
| unset [-v] NAME ... | `unset EDITOR` |
| free [unit] [information options] | `free -h --verbose` |
| lscpu [information options] | `lscpu --json` |
| lsblk [options] | `lsblk -o 'NAME,SIZE,FSTYPE,MOUNTPOINTS'` |
| lsusb [options] | `lsusb --all` |
| lspci [options] | `lspci --plain` |
| sysinfo [options] | `sysinfo --full --partitions --copy` |
| pgrep [options] PATTERN | `pgrep -il 'powershell|pwsh'` |
| watch [-n SECONDS] [--count N] [--] COMMAND [ARG ...] | `watch -n 1 --count 3 { Get-Date -Format T }` |

All commands also support --help. Presentation flags apply only where described; export/unset/watch do not accept the shared information options. The sections below define the exact subset rather than implying full upstream equivalence.

## Shell

| Command | Supported Options | Operands |
| --- | --- | --- |
| `which` | `-a`, `--all`, information options | One or more literal command names or paths. |
| `UnixPS\type` | `-a`, `-t`, `-p`, information options | One or more literal command names or paths. |
| `export` | `-p`, `--help` | Zero or more `NAME=VALUE` assignments. |
| `unset` | `-v`, `--help` | One or more environment names. |

`which` searches PowerShell application and external-script resolution, omitting aliases and functions. It returns the first external match per operand unless `-a` is used. Git for Windows also ships a separate `which.exe`; UnixPS does not add Git's Unix utilities to PATH.

`type` reports actual PowerShell resolution, including UnixPS's direct native aliases in Unix mode. `-t` prints the command kind; `-p` prints a path only when the resolved command is external. `-a` includes all matches. `-t` and `-p` are mutually exclusive. Unix mode selects UnixPS type; Native mode preserves PowerShell's Get-Content alias and requires `UnixPS\type`. No interactive command rewriting is added.

`export` modifies the current process environment, which child processes inherit. It does not export PowerShell variables or functions. Zero operands or `-p` lists process environment entries as `NAME=VALUE`, without Bash shell quoting. Assignment values may contain `=`. Names follow `[A-Za-z_][A-Za-z0-9_]*`; names are case insensitive on Windows. Empty values are rejected. All assignments are validated before changes begin. An operating system failure during mutation may leave earlier valid assignments applied.

`unset` removes environment variables, including already absent names. It does not remove PowerShell variables, functions, or persistent user/machine environment settings. Neither shell-state command emits success output for changes.

## System

| Command | Supported Options | Windows Source |
| --- | --- | --- |
| `free` | `-h`, `--human`; `-b`, `--bytes`; `-k`, `--kibibytes`; `-m`, `--mebibytes`; `-g`, `--gibibytes`; information options | `Win32_OperatingSystem`, `Win32_PageFileUsage`. |
| `lscpu` | `-J`, information options | `Win32_Processor`, one record per socket. |
| `lsblk` | `-f`, `--fs`; `-b`, `--bytes`; `-l`, `--list`; `-p`, `--paths`; `-o`, `--output LIST`; `-J`; information options | Storage providers plus optional unmounted `Win32_Volume` metadata. |
| `lsusb` | `-v`, `--all`, information options | Present PnP records with the `USB\` enumerator. |
| `lspci` | `-v`, information options | Present PnP records with the `PCI\` enumerator. |
| `sysinfo` | `--full` (`--verbose` alias), `--partitions`, `--no-partitions`, `--copy`; information options | CIM CPU/RAM/board, DXGI GPU memory, physical Storage inventory. |

`sysinfo` reports only CPU, GPU, RAM, motherboard where available, and physical storage. Default storage groups matching capacity/media records. `--full` adds hardware details without enabling partitions. Partition flags are independent, hidden by default, and use last-flag precedence. `--copy` copies the selected report without ANSI while retaining console output; `--json --copy` copies JSON. Unknown fields remain null or explicitly unavailable. Memory uses GiB and transfer rates use MT/s; physical disk capacity uses decimal GB/TB. Shared GPU memory is a limit, not dedicated VRAM. Partition mapping requires a unique exact provider identity/size association; unavailable mappings are not guessed. Review custom mount paths before sharing. See [hardware reporting](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/sysinfo.md).

```powershell
sysinfo
sysinfo --full
sysinfo --partitions
sysinfo --full --partitions --no-partitions
sysinfo --copy
sysinfo --full --json
sysinfo --full --json --copy
sysinfo --plain --color=always
sysinfo --colour=never
```

Default output is a concise hardware summary; full adds per-socket specifications, driver-reported GPU memory fields, installed/usable RAM and module details, board and physical disk models/buses. JSON is one object with CPU/GPU/Motherboard/Storage arrays and RAM metadata. Empty arrays and nulls represent absent/unknown data. No serials, hardware UUIDs, product keys, account, hostname or network fields are included by this report. Optional mount-folder names and firmware strings still require review. Clipboard failure returns status 2; clipboard availability is session-dependent. Copy is opt-in and never includes ANSI. --plain/--json suppress styling even with always.

![UnixPS sysinfo displaying the default CPU, GPU, RAM, motherboard and storage summary](https://raw.githubusercontent.com/Haru3S/UnixPS/main/.github/assets/screenshots/sysinfo-summary.png)

```powershell
free -b --json
lscpu --verbose
lsblk -f --plain
lsusb -v
lspci --json
```

System commands do not accept device selectors or positional operands in this version.

`free` defaults to KiB. Select at most one unit option. Physical memory used is Windows visible physical total minus free physical memory. The Page row aggregates allocated pagefiles and their current usage; it is not commit charge or Linux swap behavior. Linux cache, buffers, and shared columns are omitted. JSON returns raw byte counts. `--verbose` adds utilization bars to text output.

`lscpu` text reports architecture, total CPU(s), socket count, model, Windows vendor, and each socket's core/logical-processor counts. Extended text and JSON add reported address/data widths, enabled cores, current/max MHz, SMBIOS L2/L3 sizes in KiB, socket designation, and WMI virtualization fields. Missing values remain unknown. WMI false values can reflect OS/hypervisor visibility; they are not inferred CPU feature flags. No NUMA, affinity, per-level cache sharing, or uniform threads-per-core ratio is invented.

`lsblk` labels disks/partitions using Windows numbers. Default output includes meaningful mountpoints; volume GUID access paths are retained in JSON and extended output rather than used as default mountpoints. `-f` shows FSTYPE, LABEL, SIZE, and MOUNTPOINTS. An exact access-path match to Win32_Volume can supply EFI filesystem metadata omitted by Storage; no partition is mounted and FAT32 is never inferred from a partition type.

`-o 'NAME,SIZE,FSTYPE,LABEL,MOUNTPOINTS,MODEL'` selects supported columns; quote comma-separated lists because PowerShell parses bare commas as arrays. TYPE and MOUNTPOINT are also accepted. Unsupported columns such as Linux UUID or MAJ:MIN are errors. `-p` uses full Windows IDs in NAME. Long fields wrap. JSON keeps Id, Parent, VolumeId, AccessPaths, GptType, PartitionType, and full raw byte sizes; it remains a flat UnixPS-specific array. Dynamic/partitionless/complex storage layouts need broader validation. Optional volume metadata failure leaves filesystem details unknown, with a verbose warning; required provider failures are errors.

`lsusb` shows vendor:product IDs and device names. MI identifiers mark composite interface nodes. Default text hides an interface only when Windows reports a parent present in the inventory; `--all`, `-v`, and JSON retain every present record. An enumerator record is not a guarantee of a separate physical device. USB bus/device addresses and raw descriptors are not fabricated.

`lspci` shows vendor:device IDs, names, and BDF where valid Windows bus-number/address properties are available. Text and JSON sort numerically by bus, device, and function, with unknown addresses last and instance IDs breaking ties. The address high word supplies device number and low word supplies function. PCI segment remains unknown; no zero domain is assumed. Missing optional properties leave BDF blank. JSON retains numeric components, LocationInfo, InstanceId, class/status, and all identifiers. Extended text retains complete Windows identifiers and wraps them. Required PnP enumeration failure is an error; optional metadata can remain unknown.

![UnixPS lsusb and lspci displaying USB device records and PCI bus addresses](https://raw.githubusercontent.com/Haru3S/UnixPS/main/.github/assets/screenshots/device-tools.png)

## Processes

| Command | Supported Options |
| --- | --- |
| `pgrep` | `-l`, `--list-name`; `-a`, `--list-full`; `-f`, `--full`; `-c`, `--count`; `-i`, `--ignore-case`; `-x`, `--exact`; `-v`, `--inverse`; information options. |
| `watch` | `-n`, `--interval SECONDS`; `-x`, `--exec`; `-t`, `--no-title`; `--count N`; `--help`. |

`pgrep` requires exactly one .NET regular expression. Names omit `.exe`. Matching is case sensitive unless `-i` is supplied; `-x` anchors the whole string. The current PowerShell host is excluded. Regex evaluation has a one-second timeout per process. `-f` matches command lines and `-a` displays them; either requires CIM. Inaccessible command lines are null and cannot be evaluated for full matching, even with inverse matching. `--verbose` adds process names. `--json` returns matching records and takes precedence over count/name display. The `-v` flag retains its upstream meaning of inverse matching.

`watch` invokes a command name/path and separate literal arguments, or a PowerShell script block. It does not run a Unix shell or evaluate command strings. Parsing stops at the command operand so subsequent flags belong to the child. `-x` documents the direct invocation already used by default.

```powershell
watch -n 0.5 --count 4 { Get-Process | Sort-Object CPU -Descending | Select-Object -First 5 }
watch --count 1 powershell.exe -NoProfile -Command 'Get-Date'
```

The interval is a delay after each completed invocation, between 0.1 and 86400 seconds. Interactive mode repaints the complete cached snapshot when the terminal changes size. Direct native exe snapshots run in owned Windows Job Objects, so Q/Ctrl+C can cancel a long-running snapshot and its ordinary descendants without terminating unrelated processes. Cursor visibility, main-screen state, and temporary Ctrl+C input mode are restored in `finally`. Native text uses the host output encoding and merged stderr; CSI styling is stripped. Child stdin is NUL, so interactive prompts are unsupported. Script blocks/functions/scripts keep caller-session semantics: while one is blocked, Q/resize polling waits and ordinary host Ctrl+C remains available. Noninteractive use requires `--count`; snapshots go to the success stream. This is text capture, not byte transport. Full-screen mode should be invoked directly; forced host termination cannot guarantee restoration. See [watch lifecycle](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/watch.md).

## Status and Output

UnixPS sets `$LASTEXITCODE` without exiting the session:

| Status | Meaning |
| --- | --- |
| `0` | Success. |
| `1` | Missing `which`/`type` match, or no `pgrep` match. |
| `2` | Argument, regex, or provider error. |
| `130` | Ctrl+C handled during an interactive direct-native watch snapshot. |

`watch` retains the last native child's status where applicable. Inspect `$LASTEXITCODE` immediately; later native commands can replace it. Error records use PowerShell's error stream. `$ErrorActionPreference = 'Stop'` converts them to terminating errors. A nonterminating error's effect on `$?` depends on PowerShell function/pipeline semantics, so scripts should use the documented status explicitly.

Human tables align numeric columns, allocate width according to demand, and wrap long fields. Very narrow screens use stacked fields. Width calculations count characters rather than terminal cells; wide glyphs/combining characters can misalign. JSON retains raw values. Commands emit strings rather than PowerShell formatting records, with automatic ANSI only for direct supported-terminal output. Assignments, ordinary captures, pipelines, redirection, NO_COLOR, JSON, and plain output suppress automatic ANSI. Explicit always/never override automatic behavior; JSON/plain always stay clean. Unusual dynamic invocation can require explicit plain output.

Unix mode uses native `.exe` launchers for color-capable Coreutils commands (`ls` and `grep` on the validated installation; `dir`/`vdir` when supplied by the same package). Other Coreutils aliases remain direct. Implicit color is terminal-sensitive and disabled for redirected/captured stdout, NO_COLOR, configured Never, and native ls -f/--zero. Explicit --color options are preserved, including always into a pipe. Option values such as grep -e '--color=never' are not mistaken for color switches; `--` still ends options.

Launchers forward the original argument text and inherited standard handles; no PowerShell function converts native bytes to strings. Theme-derived LS_COLORS/GREP_COLORS are child-only defaults, preserving existing palettes. PowerShell 5.1 still has its own text-pipeline limits; 7.4+ native-to-native byte pipelines remain supported. Native mode/direct paths are unchanged. TERM=dumb can suppress forced color in Coreutils itself. First-use compilation uses the installed Windows Framework compiler, caches locally, and fails clearly if unavailable. Each wrapped call adds a local .NET launcher process; no global rendering policy, terminal theme, or input hook is changed.
