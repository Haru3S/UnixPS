# UnixPS Context

UnixPS is a Windows-native PowerShell compatibility module authored by **Phoxy Fox**. Current version is **0.2.0**. UnixPS.psd1 is authoritative; root version.txt mirrors it as MAJOR.MINOR.PATCH. Personal use remains the scope. No publication, release infrastructure, dependency installation, telemetry, remote push, or history rewrite is authorized by this work.

## Current Owner Decisions

- The owner installed v0.1.0 successfully under PowerShell 7.7.1 and verified automatic import, Oh My Posh, the main hardware commands, which, and pgrep. Their earlier total profile loading measurement was 814 ms; it is not a benchmark of this refinement.
- The owner observed a startup conflict while Inshellisense initialization was enabled: a PowerShell 7 banner followed by an active 5.1 process. Removing that initialization resolved the observed issue. Internal cause is unverified; no installer correction is attributed to it.
- This refinement must not edit the live profile or unrelated terminal settings. None were edited.
- The owner's configuration selects Compatibility.CommandMode = Unix and Appearance.Theme = Catppuccin (Mocha), with automatic color.
- Preserve direct native execution, full cmdlet names, native argument/exit/stream behavior, and Oh My Posh. No competing PSReadLine hook, rewriting, or Coreutils function wrapper.
- Maintain context, developer/user documentation, local reports and changelog. Reports and root CHANGELOG.md remain ignored. AGENTS.md contains owner-authored SemVer guidance; do not overwrite unrelated owner edits.
- Local focused Conventional Commits are authorized; remote operations remain owner-controlled. Versions advance at meaningful milestones, independently of commits. 1.0.0 should consolidate a validated foundation, not imply public release or feature completeness.

## Architecture and Implementation

The manifest exports eleven functions: which, type, export, unset, free, lscpu, lsblk, lsusb, lspci, pgrep, watch. PowerShell 5.1 is the minimum; PowerShell 7.4+ provides supported native byte-stream preservation. No runtime dependencies beyond built-in .NET/CIM/Storage/PnpDevice providers.

Native mode retains normal PowerShell precedence; import using -ArgumentList Native for a per-import override. Unix mode installs runspace-global aliases to discovered Coreutils executable paths and module-qualified UnixPS functions, including type. Discovery uses PATH or registered install locations and Coreutils executable ProductName metadata, not a hardcoded path or multicall command. Full cmdlet names remain available. Scripts using short PowerShell aliases may change behavior in Unix mode; use full cmdlet names or Native mode. Caller-local/Constant aliases can retain priority; ReadOnly aliases are replaced reversibly.

private/session.ps1 runs via ScriptsToProcess in caller context and supplies an immediately consumed temporary alias bridge. This keeps restored aliases from being deleted during module cleanup. Alias records include target, options, description, and original module ownership; OnRemove restores only still-owned aliases and preserves later user edits/removal. Original module aliases are restored through their loaded owner; unloaded owners are not resurrected. Functions are masked, not replaced, with NoClobber imports. Reimport with Force unloads/restores before applying the new mode.

Public entry points pass InvocationInfo to an invocation-local output context. Auto color requires a supported terminal and checks pipeline length, source AST capture/assignment/redirection, and external callers. JSON/plain override all styling; explicit always/never override auto; NO_COLOR suppresses auto. The tool environment inherits NO_COLOR=1 and TERM=dumb; those were changed only inside temporary terminal test children. No global PSStyle rendering preference or unrelated application force-color variable is set. Dynamic/custom-host cases remain conservative and support explicit plain/color options.

Shared formatting allocates column widths by demand, wraps complete values, stacks fields on narrow screens, and applies semantic Catppuccin foreground roles. JSON arrays retain raw values. Widths count characters, not terminal cells.

Hardware changes:
- free retains physical/pagefile accounting, with semantic bars and provider comparisons.
- lscpu uses upstream-style summary labels and per-socket values. JSON/verbose add WMI address/data widths, enabled cores, clocks, SMBIOS L2/L3 sizes, socket designation, and virtualization fields. No inferred feature flags, NUMA, affinity, or uniform threads-per-core. WMI false virtualization fields do not establish absent hardware capability.
- lsblk defaults to meaningful mountpoints, with full Windows IDs/access paths in JSON/extended output. Exact Win32_Volume access-path matching supplies reported unmounted EFI filesystem/label data without mounting or assuming FAT32. -o quoted column lists and -p paths are supported; unavailable Linux columns are rejected. Optional metadata failure remains unknown with verbose diagnostics.
- lsusb shows VID:PID and names. MI interface records are hidden in default text only when Windows reports a present parent; JSON, verbose, and --all retain them.
- lspci shows VEN:DEV and BDF only from valid Windows bus-number/address properties. Address high word is device, low word function. Segment remains unknown. Full instance/location data is retained; no USB bus/device address or PCI domain is fabricated.
- watch saves cursor visibility, refreshes an alternate screen, and restores state in finally. Finite noninteractive snapshots remain available.

Native ls retains its no-color default. LS_COLORS selects a palette but does not enable color; --color=auto is still needed. Installed uutils also checks TERM compatibility before forced color. Preserve direct executable semantics rather than injecting default arguments through wrappers. Native auto-color without flags is a known upstream/interface limitation, not silently claimed implemented.

## Environment

Windows 11 Home x64 build 26300.10251, display 26H2. Legacy registry ProductName says Windows 10 Home; CIM confirms Windows 11. Tool default host is Windows PowerShell 5.1.26100.10248. PowerShell 7.7.1 was found via the current-user App Paths registration and Store package at C:\Program Files\WindowsApps\Microsoft.PowerShell_7.7.1.0_x64__8wekyb3d8bbwe\pwsh.exe. Discover it dynamically on other machines.

Owner shell exposes individual Coreutils 2026.9.3 executables through PATH and no accessible multicall command. The tool process retains an older PATH; registry fallback works. Executable metadata identifies coreutils; installed ls reports uutils 0.11.0. Existing Coreutils file/text utilities and uptime are reused. Oh My Posh 29.26.0 is installed. Pester 3.4.0 is available; its Should Throw implementation is incompatible with this 7.7.1 host, so tests use explicit try/catch assertions. No testing dependency was installed.

Restricted CIM queries can be denied. Authorized read-only processes outside that restriction validated real providers. Hardware is Ryzen 5 7520U, four cores/eight logical processors, one Micron 512110190592-byte disk, eight present USB and 28 PCI records at validation. EFI FAT32 was reported directly by Win32_Volume. Values remain dynamic, never hardcoded.

## Validation and Remaining Work

The current suite contains 60 Pester tests, plus standalone integration, optional live provider, and actual ConPTY terminal checks. See docs/reports/refinement-validation.md for final host-specific results and local commit IDs.

Integration covers both modes, conflicts, full cmdlet access, natural ls -lah, direct native argument equivalence, native statuses, isolated automatic profile initialization, alias/options/module-owner restoration, later user edits, version synchronization, and every byte value through aliases on 7.4+. Fixtures stay under tests/.tmp-* and cleanup validates absolute paths before recursive deletion.

Live comparisons cover physical/pagefile arithmetic, per-socket CPU data, disks/partitions, reported filesystems/meaningful mountpoints, and USB/PCI records. Terminal tests cover actual default/forced/disabled policies, captures/pipes/redirect/plain/JSON, NO_COLOR, watch finite refresh, Q/Ctrl+C, and restoration sequences. No live profile was touched by these tests.

Outstanding: actual window resizing and long-running-child cancellation for watch; unusual dynamic/custom-host captures; broad multi-socket/cache/virtualization visibility; dynamic/complex/partitionless storage; other Windows editions/locales; robust native ls default color is unavailable without changing its invocation strategy. Native PowerShell 5.1 cannot preserve arbitrary native bytes. Empty environment values remain rejected for 5.1 compatibility. Additional commands remain deferred; reuse existing tools and research Windows APIs first.

Install/uninstall retain byte-preserving UTF-8/UTF-16 recorded import blocks, current-user targets, WhatIf, conservative edited-block refusal, and atomic profile replacement. No change to the installer was required for the reported Inshellisense incident. Installation records must remain beside their profiles; concurrent profile/state updates are not transactional.

References: README.md, .github/wiki/Commands.md, docs/dev/architecture.md. Local reports include refinement-research.md, refinement-validation.md, and earlier discovery/validation history.
