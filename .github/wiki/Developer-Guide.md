<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Developer guide

UnixPS is a script module with twelve public entry points, private argument/configuration/presentation/compatibility helpers, source-built native color launchers, lazy watch/DXGI helpers, and separate installation/packaging scripts. Public commands use literal PowerShell argument arrays and shared status/error handling. Hardware discovery remains on demand. See [architecture](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/architecture.md), [hardware reporting](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/sysinfo.md), [native colors](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/native-color.md), and [watch lifecycle](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/watch.md).

## Validation

Run in each supported host, without changing persistent execution policy or profiles:

```powershell
powershell.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File tests/run.ps1 -Extended
pwsh.exe -NoProfile -NonInteractive -ExecutionPolicy Bypass -File tests/run.ps1 -Extended
```

The base suite parses source and runs Pester with deterministic providers. Extended checks use fresh child hosts for native arguments/status/bytes, discovery/alias restoration, licensing, archives/lifecycle, owned watch jobs and real ConPTY behavior. Clipboard tests mock the API boundary; manual clipboard use is opt-in. Live hardware checks are read-only in tests/live.ps1 and tests/sysinfo-live.ps1. Terminal checks require a real ANSI console and disposable process-only TERM/NO_COLOR settings. Never claim unavailable hardware or other architectures are qualified from fixtures.

Measure startup independently from profiles/Oh My Posh using tests/benchmark-startup.ps1. Compare isolated equivalent baseline/candidate sources sequentially, without concurrent suites. Fresh means a new runspace, not flushed OS caches; warm means reimport in the same process. Record cache policy, sample ranges and first-use compilation separately. See [performance methodology](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/performance.md).

## Build and lifecycle

```powershell
.\build\package.ps1 -Kind Source -OutputDirectory .\dist\source
.\build\package.ps1 -Kind Runtime -OutputDirectory .\dist\runtime
```

Archives retain legal notices and required native/build source. Runtime excludes tests, build infrastructure and internal context; source retains development files. Runtime package.json inventories relative paths and SHA-256 hashes for integrity, not publisher authentication. Use isolated -Root/-ProfilePath fixtures for installation, activation, upgrade, rollback, recovery and removal; preserve live configuration. See [distribution design](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/distribution.md).

## Maintenance

Use four-space indentation, LF, UTF-8, readable control flow and explicit resource cleanup. Comments should explain non-obvious Windows/PowerShell behavior, ABI assumptions, ownership or constraints. Keep functional corrections separate from formatting-only changes. Avoid new runtime dependencies, speculative caches and unnecessary redesign. Preserve native execution guarantees and interfaces when maintaining owned commands.

Use Conventional Commits and semantic versions, with UnixPS.psd1 authoritative and version.txt synchronized. Preserve historical versions in reports/documentation. Original code/configuration/examples are GPL-3.0-or-later; prose is CC-BY-4.0; upstream notices remain unchanged. Public help/errors/docs and commit messages remain professional. See [Licensing](https://github.com/Haru3S/UnixPS/wiki/Licensing) and the [screenshot guide](https://github.com/Haru3S/UnixPS/blob/main/.github/assets/screenshots/README.md) before adding assets.

Edit the authoritative Wiki sources under `.github/wiki/`. The **Wiki Synchronization** GitHub Actions workflow publishes them one-way after relevant pushes to `main` and supports manual retries. Direct Wiki edits are overwritten on synchronization. See [Wiki synchronization](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/wiki-synchronization.md) for setup, credential requirements, validation and troubleshooting.

The [bootstrap and release guide](https://github.com/Haru3S/UnixPS/blob/main/docs/dev/bootstrap.md) covers the self-contained installer, integrity boundary, fixture tests and tag-driven Windows release packaging. Remote installation requires publication of the bootstrap and matching Runtime/Source/checksum assets. Main pushes do not publish packages. Keep the release workflow separate from Wiki synchronization.
