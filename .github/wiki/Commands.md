# Commands

UnixPS uses PowerShell syntax with a subset of conventional Unix options. Flags are case sensitive. Combined flags such as `pgrep -ilx` work. Value options support `--name=value`, `--name value`, and attached short values. `--` ends UnixPS option parsing. Quote arguments containing spaces, regular expressions, or PowerShell metacharacters.

All commands provide `--help`. Unknown options and extra operands are errors. Information commands also accept `--json`, `--plain`, `--color=auto|always|never`, and `--verbose`. JSON takes precedence over text formatting and contains an array, including for a single result. Numeric memory and storage values in JSON are bytes.

## Shell

| Command | Supported Options | Operands |
| --- | --- | --- |
| `which` | `-a`, `--all`, information options | One or more literal command names or paths. |
| `UnixPS\type` | `-a`, `-t`, `-p`, information options | One or more literal command names or paths. |
| `export` | `-p`, `--help` | Zero or more `NAME=VALUE` assignments. |
| `unset` | `-v`, `--help` | One or more environment names. |

`which` searches PowerShell application and external-script resolution, omitting aliases and functions. It returns the first external match per operand unless `-a` is used. Git for Windows also ships a separate `which.exe`; UnixPS does not add Git's Unix utilities to PATH.

`type` reports PowerShell's actual precedence: aliases, functions, cmdlets, and external commands. `-t` prints the PowerShell command kind; `-p` prints a path only when the resolved command is external. `-a` includes all matches. `-t` and `-p` are mutually exclusive. PowerShell's existing `type` alias remains unchanged. Coreutils' interactive rewriting can select an external command after input is read; `type` and `Get-Command` inspect PowerShell resolution before that rewriting.

`export` modifies the current process environment, which child processes inherit. It does not export PowerShell variables or functions. Zero operands or `-p` lists process environment entries as `NAME=VALUE`, without Bash shell quoting. Assignment values may contain `=`. Names follow `[A-Za-z_][A-Za-z0-9_]*`; names are case insensitive on Windows. Empty values are rejected. All assignments are validated before changes begin. An operating system failure during mutation may leave earlier valid assignments applied.

`unset` removes environment variables, including already absent names. It does not remove PowerShell variables, functions, or persistent user/machine environment settings. Neither shell-state command emits success output for changes.

## System

| Command | Supported Options | Windows Source |
| --- | --- | --- |
| `free` | `-h`, `--human`; `-b`, `--bytes`; `-k`, `--kibibytes`; `-m`, `--mebibytes`; `-g`, `--gibibytes`; information options | `Win32_OperatingSystem`, `Win32_PageFileUsage`. |
| `lscpu` | `-J`, information options | `Win32_Processor`, one record per socket. |
| `lsblk` | `-f`, `--fs`; `-b`, `--bytes`; `-l`, `--list`; `-J`; information options | `Get-Disk`, `Get-Partition`, associated `Get-Volume`. |
| `lsusb` | `-v`, information options | Present PnP records with the `USB\` enumerator. |
| `lspci` | `-v`, information options | Present PnP records with the `PCI\` enumerator. |

System commands do not accept device selectors or positional operands in this version.

`free` defaults to KiB. Select at most one unit option. Physical memory used is Windows visible physical total minus free physical memory. The Page row aggregates allocated pagefiles and their current usage; it is not commit charge or Linux swap behavior. Linux cache, buffers, and shared columns are omitted. JSON returns raw byte counts. `--verbose` adds utilization bars to text output.

`lscpu` reports Windows architecture, manufacturer, model, cores, and logical processors for each socket. Extended text and JSON include maximum clock MHz. It does not infer NUMA, CPU affinity, cache topology, or a uniform threads-per-core ratio.

`lsblk` labels disks and partitions using their Windows numbers. Full Windows disk paths and partition identifiers are retained in JSON `Id` fields. JSON is a flat array with `Parent` identifiers; it is not util-linux's JSON schema. Filesystem details and access paths are included in JSON and shown in text with `-f`. Volumes without partitions, dynamic disks, and complex storage relationships need further validation. A provider or association failure is reported rather than replaced with invented metadata.

`lsusb` and `lspci` list Windows PnP device instances, not Linux bus addresses or raw USB/PCI descriptors. Composite USB functions can appear as multiple records. `-v` adds class and status to text; JSON always includes them. Unavailable providers produce errors.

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

The interval is a delay after each completed invocation, between 0.1 and 86400 seconds. Interactive mode refreshes the alternate screen, recalculates dimensions, and restores cursor visibility and the main screen in `finally`. Press Q between refreshes or use Ctrl+C. Key polling occurs after command completion; a long-running child delays refresh and Q handling. Noninteractive use requires `--count`; snapshots go to the success stream. Child output is collected as text and CSI sequences are stripped. Full-screen mode uses terminal APIs and should be invoked directly rather than embedded in a PowerShell pipeline. Forced host termination cannot guarantee terminal restoration.

## Status and Output

UnixPS sets `$LASTEXITCODE` without exiting the session:

| Status | Meaning |
| --- | --- |
| `0` | Success. |
| `1` | Missing `which`/`type` match, or no `pgrep` match. |
| `2` | Argument, regex, or provider error. |

`watch` retains the last native child's status where applicable. Inspect `$LASTEXITCODE` immediately; later native commands can replace it. Error records use PowerShell's error stream. `$ErrorActionPreference = 'Stop'` converts them to terminating errors. A nonterminating error's effect on `$?` depends on PowerShell function/pipeline semantics, so scripts should use the documented status explicitly.

Human tables align numeric columns and truncate long fields with `~`. Width calculations use string length, not terminal cell width; wide glyphs and combining characters can misalign. JSON retains full values and is the supported structured interchange format. Default output is plain strings, not PowerShell formatting records. No Coreutils wrappers or native-pipeline transforms are installed.
