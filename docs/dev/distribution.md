<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Runtime distribution and package lifecycle

UnixPS 1.2.0 separates a runtime payload from the repository-based development workflow. The runtime ZIP and package manager support local installation; a production installer and WinGet manifest are not yet implemented.

## Archive contents and reproducibility

```powershell
.\build\package.ps1 -Kind Source -OutputDirectory .\dist\source
.\build\package.ps1 -Kind Runtime -OutputDirectory .\dist\runtime
.\tests\distribution.ps1
```

Source archives include source, tests, development documentation, AGENTS.md, packaging/build scripts, licenses and assets. Runtime archives omit tests, the archive builder, development context/instructions and repository settings. They include runtime PowerShell source, native launcher/watch/DXGI source, semantic themes, user/technical reference documents, installation/activation tools, both official legal texts, scope and third-party notices, and all incorporated MIT notices. The runtime README is adapted to the extracted payload; development reports, Git metadata, fixture state, external dependencies and generated executables are excluded from both kinds.

Source archives also include `.github/workflows/wiki.yml` and `build/sync-wiki.ps1` for reproducible maintenance of the publishing infrastructure. Runtime archives omit workflows and build helpers. The [Wiki synchronization guide](wiki-synchronization.md) describes authentication and validation; archives never contain publishing credentials.

Version 1.2.0 also includes `bootstrap.ps1`, `build/release.ps1` and the separate release workflow in Source. Runtime retains the lifecycle manager but omits the bootstrap and publishing infrastructure. The [bootstrap and release guide](bootstrap.md) describes the pending remote installation path, default current-host activation, dependency consent, pre-execution validation and exact first-release publication steps. Checksums are emitted beside both archives; no ordinary main push publishes a release.

Files are ordered consistently and ZIP timestamps are fixed to 2000-01-01. The same inputs produce byte-identical archives on each tested host. Deflate implementations may differ across .NET versions; cross-host byte identity is not promised. Runtime package.json records version, relative paths and SHA-256 hashes. This detects accidental changes and supports immutable-version verification; it is not a signature or proof of publisher authenticity. Future distribution must establish a trusted artifact URL/hash and signing policy separately.

Both archive kinds retain the complete portable Wiki and referenced artwork. PNG/JPEG/WebP files are admitted only under .github/assets/screenshots, alongside its Markdown provenance inventory; raw capture transcripts and unrelated raster assets are excluded. The documentation includes two supplied terminal PNGs, sysinfo-summary.png and device-tools.png, with unchanged image bytes. Keep the curated set small so runtime documentation does not bundle raw capture sessions. Wiki image URLs target the main repository; offline renderers can retarget them to the included image files. Asset selection is covered by disposable package fixtures and does not present those fixture pixels as screenshots.

## Installation and optional activation

Run the manager from an extracted runtime archive:

```powershell
.\packaging\manage-package.ps1 -Action Install -WhatIf
.\packaging\manage-package.ps1 -Action Install
.\packaging\manage-package.ps1 -Action Activate
```

The per-user default root is LocalApplicationData/UnixPS. -Root selects a dedicated alternative directory; -ProfilePath selects an explicit host profile for activation/deactivation. Installation validates inventory and legal/source files, stages an entire version, and atomically publishes its directory and version-selection JSON. An exclusive package.lock serializes management operations. No profile is touched during Install. Configuration lives separately at root/config.psd1 and is copied only if absent; upgrades preserve its exact bytes. Original code files in versions/<version> are never overwritten in place. Native launcher caches may be populated inside that writable per-user version directory.

Bootstrap installation passes `-NoDowngrade`. This check re-reads selected state under the manager's exclusive lock and refuses an older candidate. Direct manager installation retains its existing explicit behavior; Rollback remains the supported deliberate switch to the retained previous version. Existing config and lock paths reject links. Profile activation is still separate from package staging, even when the bootstrap requests both by default.

Activate adds the exact recorded block through the existing byte-preserving installer. Its stable root/activate.ps1 follows state.json and imports the selected manifest globally with the separate configuration path. It does not change PATH, terminal/Oh My Posh settings, installed dependencies, or execution policy. Existing repository install.ps1/uninstall.ps1 behavior remains the default; optional -ActivationScript supports this stable package entry point. Multiple explicitly activated host profiles can be recorded.

## Upgrade, rollback, recovery and removal

| Action | Behavior |
| --- | --- |
| Install from a new payload | Retain previous version, select the validated new version, preserve external config and stable profile bytes. An identical active-version reinstall is a no-op apart from repairing a missing stable shim/default config. Existing configuration is never replaced. A differing same-version payload is refused. |
| Rollback | Select the retained previous version; do not rewrite configuration or profiles. |
| Recover | Restore a valid saved state pointer after corruption/interruption, preserving the known-good backup. A staged version already moved into place can be selected by reinstalling an identical verified payload. |
| Deactivate | Remove the exact recorded host-profile block; refuse edited blocks. |
| Uninstall | Preflight managed paths/file locks, deactivate recorded profiles, remove managed version/staging directories and selection/shim files. Preserve user configuration and the dedicated root/lock file. |

Close sessions using a version before uninstalling it. The manager never terminates them. Linked paths and edited activation shims are refused. Unknown directories are retained. Package pointer writes are atomic, but profile edits and package selection are separate filesystem operations; a crash between them may require an idempotent Activate/Deactivate retry or Recover. A crash during first installation may leave configuration or an unselected verified version for explicit retry. Older package versions are retained until removal, so upgrades can consume additional disk space. Custom palette files edited inside a version are not automatically migrated; preserve those separately and review new catalogs explicitly.

## Installer format evaluation

| Format | Assessment |
| --- | --- |
| Runtime ZIP + PowerShell manager | Implemented and fixture-tested now. Good for review/manual deployment; not a complete WinGet installer with Apps & Features registration. |
| Per-user MSI/WiX | Recommended next production-installer candidate: standard registration, silent install/remove, upgrade codes and repair semantics. Needs a stable package identity, build tooling/signing policy, transaction integration, and tests; no toolchain installed in this cycle. Keep writable config/cache in per-user data and activation opt-in. |
| Inno/other EXE bootstrapper | Viable alternative, with explicit silent switches, exit codes, registration, uninstall/recovery behavior and signing. Microsoft Coreutils itself currently uses Inno; that does not require UnixPS to do so. |
| MSIX | Package identity/update support, but immutable package paths and per-user mutable data require a different activation/cache design and signing/distribution choices. Deferred. |
| Portable EXE / ZIP nested installer | WinGet supports these declared types, but a loose ps1 is not a supported nested installer type. A ZIP of module files must not be misrepresented as an already supported portable executable installer. |

## Current WinGet research

The reviewed [installer schema 1.12.0](https://github.com/microsoft/winget-cli/blob/master/schemas/JSON/manifests/v1.12.0/manifest.installer.1.12.0.json) defines installer type, scope, architectures, nested installers, dependencies, switches and success/return codes. Actual manifests need a verified package identity/version/publisher/license/description, real immutable installer URLs and SHA-256 hashes, correct installer type/architecture/scope, working silent installation and removal, upgrade/Apps & Features detection, applicable license/source URLs and notices, and supported manifest version/types. Review the [current Microsoft guidance](https://learn.microsoft.com/en-us/windows/package-manager/package/manifest) and schema again before submission; 1.12.0 is the reviewed version, not a permanent pin.

The verified Coreutils identifier is **Microsoft.Coreutils**, from its [2026.9.3 locale manifest](https://github.com/microsoft/winget-pkgs/blob/master/manifests/m/Microsoft/Coreutils/2026.9.3/Microsoft.Coreutils.locale.en-US.yaml). A future installer manifest can declare Dependencies.PackageDependencies with PackageIdentifier Microsoft.Coreutils; choose MinimumVersion only after compatibility testing. The reviewed [installer manifest](https://github.com/microsoft/winget-pkgs/blob/master/manifests/m/Microsoft/Coreutils/2026.9.3/Microsoft.Coreutils.installer.yaml) is machine-scoped Inno with elevation required, so even per-user UnixPS installation may prompt separately for that dependency. Coreutils' own installer behavior is outside UnixPS; do not silently promise profile-neutral dependency installation. No dependency was installed or changed here.

No proposed UnixPS identifier, installer URL, hash, publisher company, upgrade code or signing identity is fabricated. x64 Windows 11 with the two supported hosts was tested; do not claim ARM64/x86 or broader Windows installer support without validation.

## Licensing

All original code (including these examples) and AGENTS.md are GPL-3.0-or-later; original documentation prose is CC-BY-4.0. Both payload kinds retain the incorporated MIT palette/icon notices. Runtime source plus private/native.ps1 supplies the native launcher's source/build logic; no original binary-only artifact or third-party executable is shipped. See [licensing guidance](licensing.md) and [third-party audit](../../licenses/THIRD-PARTY-NOTICES.md). Microsoft Coreutils' top-level upstream source/packaging licenses are MIT, but exact-distribution/transitive notices remain unverified for redistribution; declaring an independently obtained dependency avoids bundling it and does not relicense it.
