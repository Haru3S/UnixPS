<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Startup performance and module discovery

An earlier uncontrolled observation recorded total profile loading changing from 814 ms to 2108 ms. Those uncontrolled observations include other components and do not establish UnixPS's contribution. The measurements below isolate UnixPS under NoProfile; Oh My Posh and other profile initialization are not invoked.

## Reproducible method

```powershell
.\tests\benchmark-startup.ps1 -Samples 5 -MeasureCompilation -OutputPath .\docs\reports\startup.json
```

Run separately with Windows PowerShell 5.1 and PowerShell 7.7.1. ModuleRoot can select an isolated checkout. Each sample starts the same host with NoProfile/NonInteractive, times only Import-Module using Stopwatch, removes it, and times a second import in that process. Both Unix and Native modes are measured. Raw JSON retains every sample and phase probe. Host process creation is excluded.

"Fresh" means a new process/runspace, not flushed OS filesystem caches. "Warm" means reimport in that same process. Existing native color-launcher cache entries are retained and prewarmed for comparison. No system cache flush/reboot, live profile modification, or persistent discovery cache is involved. MeasureCompilation separately builds one ls launcher into an isolated empty cache and times its next cache hit; that cost is not folded into cached-import timing. The probe cleans its own fixtures after children exit.

For the final comparison, an isolated git archive of the exact 0.3.0 baseline **11bc1be** was prewarmed, then five samples per mode were collected sequentially for baseline and candidate, first on 5.1 then 7.7.1. Do not run competing tests while collecting results. Machine/background-load variance remains; these are single-machine medians, not a universal startup guarantee. Raw final data are locally ignored startup-baseline/after-5/7-paired.json files under docs/reports.

## Measured results

Milliseconds, median of five:

| Host / mode | Baseline fresh | Candidate fresh | Baseline warm | Candidate warm |
| --- | ---: | ---: | ---: | ---: |
| Windows PowerShell 5.1 / Native | 647.43 | 622.96 | 222.17 | 250.58 |
| Windows PowerShell 5.1 / Unix | 1506.93 | 1134.26 | 818.01 | 458.60 |
| PowerShell 7.7.1 / Native | 495.72 | 505.31 | 236.10 | 236.72 |
| PowerShell 7.7.1 / Unix | 1248.95 | 980.78 | 818.94 | 520.16 |

Unix fresh imports improved **24.7%** on 5.1 and **21.5%** on 7.7.1; warm reimports improved about **43.9%** and **36.5%**. Native measurements were mixed: fresh 5.1 improved about 24 ms, warm 5.1 increased about 28 ms, and 7.7.1 changed by about +10 ms fresh / +1 ms warm. Do not claim a consistent Native-mode speedup or attribute earlier total-profile observations to these changes.

An isolated ls cache-miss compilation measured 394.83 ms versus 2.51 ms for its cache hit on 5.1, and 410.24 ms versus 4.32 ms on 7.7.1. These are one trial per host, not medians. First import with uncached launcher settings pays compilation for each eligible installed command; cached-import figures do not represent that first-use cost. The existing generated-binary cache has a measured benefit and remains; no new persistent config/theme/executable-discovery cache was justified.

## Phase profiling and implementation decisions

Actual candidate Unix import phase medians:

| Phase | 5.1 ms | 7.7.1 ms |
| --- | ---: | ---: |
| Helper definitions | 111.90 | 124.21 |
| Configuration data/validation | 101.15 | 23.76 |
| Theme resolution | 91.23 | 94.48 |
| Configuration plus theme (aggregate) | 204.68 | 126.99 |
| Command registration | 114.23 | 128.74 |
| Native executable discovery | 223.94 | 266.12 |
| Native color-launcher cache lookup/initialization | 82.36 | 61.60 |
| Native alias registration | 145.13 | 86.55 |
| Compatibility initialization (aggregate) | 548.42 | 493.10 |

Aggregate rows overlap their components; medians are independent, so summing columns is not a reliable total. Stopwatch instrumentation captures import phases in private StartupTimings; later configuration probes do not overwrite them. Baseline has no intrinsic phase instrumentation. Separate warm discovery probes fell from 423.89 to 151.05 ms on 5.1 and 496.88 to 221.59 ms on 7.7.1; these are not directly interchangeable with fresh-import phase timings.

The measured discovery cost justified validating PATH first and using native RegistryKey reads instead of a provider/property pipeline for every installed program. Executable ProductName validation remains. Caller functions/aliases are snapshotted once during compatibility initialization and discarded, replacing repeated lookup misses. Command file enumeration uses .NET with deterministic registration order. Theme/config validation remains eager, with centralized upstream data and early migration errors. Deferring it would move errors into normal command use for little demonstrated gain.

Native aliases remain executable targets and initialize eagerly. A lazy PowerShell wrapper would change command type, native argument binding and byte-pipeline behavior; that tradeoff was not adopted. Interactive watch's managed native helper is compiled lazily on first use, keyed by its source and retained only in process memory. No startup Add-Type compile or new external runtime dependency is introduced.

## Discovery ownership

Previously Unix mode installed same-name aliases before NoClobber completed importing the public functions. The module export table held eleven functions while Get-Command -Module UnixPS returned zero. Unconflicted functions now import normally. Current 0.5.0 ordinary 7.7.1 Unix sessions expose all twelve; 5.1 exposes eleven because its AllScope type alias must retain the established safe compatibility path. Native mode naturally retains its built-in type shadow, and caller-local/constant aliases or caller function conflicts can hide additional names. ExportedCommands and module-qualified calls retain twelve.

No introspection cmdlet is overridden, no input rewriting is used, and caller conflicts/restoration remain reversible. tests/discovery-lifecycle.ps1 and integration fixtures cover Force reimport, module-qualified calls under conflicts, module ownership, original alias options, later user edits, both modes and native pipelines. The historical measurements above describe the 0.4.0 optimization; the 0.5.0 comparison is recorded below.

## 0.5.0 comparison

The hardware-reporting candidate was compared against an isolated exact **639eec3** (0.4.0) archive using the same harness, five samples per mode/variant/host, prewarmed native launchers and sequential NoProfile processes. No regression suites ran concurrently. Raw data are locally retained under docs/reports/0.5.0/startup-baseline/after-5/7-paired.json. These remain fresh-runspace and same-runspace measurements, not flushed-disk cold-start benchmarks.

| Host / mode | 0.4.0 fresh ms | 0.5.0 fresh ms | 0.4.0 warm ms | 0.5.0 warm ms |
| --- | ---: | ---: | ---: | ---: |
| Windows PowerShell 5.1 / Native | 687.80 | 709.70 | 247.46 | 258.17 |
| Windows PowerShell 5.1 / Unix | 3472.89 | 3355.17 | 505.11 | 488.21 |
| PowerShell 7.7.1 / Native | 559.04 | 594.28 | 263.03 | 287.82 |
| PowerShell 7.7.1 / Unix | 1144.58 | 1071.44 | 528.34 | 550.81 |

Unix fresh medians were lower by 117.72/73.14 ms; warm medians changed by -16.90/+22.47 ms. Native medians increased 21.90/35.24 ms fresh and 10.71/24.79 ms warm. No consistent speedup is claimed. Sample ranges overlap: 7.7.1 Native fresh was 548.81–562.52 ms at baseline versus 546.76–991.42 ms at candidate, and warm 251.38–277.32 versus 250.59–713.79 ms. With five samples and substantial outliers this is a single-machine regression screen, not statistical equivalence or a universal latency guarantee. The 5.1 fresh Unix runs were slower than the older 0.4.0 validation session on both baseline and candidate; those cross-session totals are not directly interchangeable or attributable to sysinfo.

Command-registration phase medians increased about 21.58/13.73 ms in 5.1 Native/Unix, and 13.44/2.68 ms in 7.7.1. This is consistent with one additional command entry; it is not evidence of hardware queries. Reporting helpers and DXGI source are deferred until first report use. Imports and help perform no hardware discovery or Add-Type compilation, verified by fixtures and live checks. No large startup regression was observed, while the small Native-mode increases and run-to-run variance remain visible. First report cost includes provider enumeration and in-memory DXGI compilation and is deliberately excluded from import timing. No new persistent cache is introduced.

## 1.0.0 consolidation comparison

Exact baseline **067b390 (0.5.0)** was exported to an isolated source directory and compared sequentially with the candidate under equivalent NoProfile hosts. Five startup samples per mode/variant/host used prewarmed launcher caches, fresh runspaces and same-process reimports. No validation suites ran concurrently. OS caches/background machine activity were not controlled or flushed; host creation and profile components remain excluded. Raw scripts/results are locally retained in docs/reports/1.0.0.

| Host / mode | 0.5.0 fresh ms | 1.0.0 fresh ms | 0.5.0 warm ms | 1.0.0 warm ms |
| --- | ---: | ---: | ---: | ---: |
| Windows PowerShell 5.1 / Native | 688.83 | 704.08 | 355.16 | 324.55 |
| Windows PowerShell 5.1 / Unix | 3389.89 | 3548.28 | 575.04 | 704.10 |
| PowerShell 7.7.1 / Native | 709.65 | 648.10 | 302.82 | 282.30 |
| PowerShell 7.7.1 / Unix | 1156.67 | 1017.93 | 599.18 | 515.05 |

Initial 5.1 Unix warm samples ranged 491.69–1264.93 ms at baseline and 471.37–1849.76 ms at candidate; the higher median warranted a focused check. Five further pairs alternated baseline/candidate order in fresh processes, prewarming before each timed reimport. Medians were **556.16 -> 523.98 ms**, ranges 492.50–841.22 and 514.41–554.10. The initial warm increase did not repeat. In the initial fresh-import phases, 5.1 candidate helpers/command registration were lower while native discovery rose about 227 ms; no unverified cause is assigned to that discovery variability. Do not discard the initial higher totals or claim universal equivalence from these small samples.

Separate live sysinfo measurements excluded module import and used three fresh processes per variant/host, timing the first report (including deferred helper/provider/native compilation) and three subsequent reports per process:

| Host | 0.5.0 first / warm ms | 1.0.0 first / warm ms |
| --- | ---: | ---: |
| Windows PowerShell 5.1 | 5953.50 / 1528.67 | 5743.66 / 1468.63 |
| PowerShell 7.7.1 | 5118.31 / 1516.43 | 5716.60 / 1664.58 |

The initial 7.7.1 warm difference warranted five alternating-order pairs in one disposable process, priming each imported source before timing its next report. Medians were **1516.68 -> 1510.81 ms**, ranges 1492.79–1544.51 and 1471.01–1563.85. That warm increase also did not repeat. First-use 7.7.1 was about 598 ms higher in the initial three-process batch; the warm-only follow-up does not erase or remeasure that first-use cost. Native compilation/provider setup and hardware/OS variability remain part of first report use, not import.

No repeatable material startup/warm-report regression was established by these checks; they do not prove a performance guarantee or qualify every hardware/provider state. Hardware discovery remains deferred, native interfaces and the launcher cache remain unchanged, and no speculative optimization/persistent cache was introduced to improve numbers. Formatting comparisons and regression suites supplement, rather than replace, measured behavior.
