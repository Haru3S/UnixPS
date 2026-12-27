<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Bootstrap and release distribution

UnixPS 1.2.0 adds a self-contained PowerShell installer for versioned GitHub Release artifacts. Publication of the bootstrap and matching release assets is required before remote installation becomes available. The runtime remains unsigned. The working Wiki synchronization workflow is separate and unchanged.

## Entry points and activation

After publication, ordinary installation and updating use:

```powershell
irm https://raw.githubusercontent.com/Haru3S/UnixPS/main/bootstrap.ps1 | iex
```

This executes remotely retrieved code. Trust in the official repository is required before executing the bootstrap; the later archive checksum cannot authenticate the bootstrap itself. Download-and-inspect is the alternative:

```powershell
Invoke-WebRequest https://raw.githubusercontent.com/Haru3S/UnixPS/main/bootstrap.ps1 -OutFile bootstrap.ps1
Get-Content .\bootstrap.ps1
.\bootstrap.ps1
.\bootstrap.ps1 -Version 1.2.0 -NoActivate
```

Review every invoked script as needed. Existing execution policy, application control and language restrictions remain in force. The installer does not set policy, unblock files or request elevation for UnixPS. `-NonInteractive` refuses a missing dependency instead of prompting. `-Root` selects a dedicated per-user directory; its default is `$env:LOCALAPPDATA\UnixPS`. `-ProfilePath` selects a profile explicitly; otherwise activation uses `$PROFILE.CurrentUserCurrentHost`. These concise parameter names are aliases for namespaced bootstrap variables, avoiding common caller-variable collisions in `iex`.

Install and Activate delegate to the verified release's existing `packaging/manage-package.ps1`. The default changes the current host's current-user/current-host profile through its recorded, byte-preserving mechanism. Windows PowerShell and PowerShell 7 have distinct profile paths; invoke the bootstrap in each host needing activation. `-NoActivate` installs without editing profiles and does not remove an existing activation. Configuration remains outside immutable version files and is never replaced on upgrade.

The running session is not imported or reconfigured. Open a new session after activation. Existing sessions can retain their loaded version until closed. Existing managed package activation is idempotent. A profile managed by a repository checkout or another installation root is refused rather than silently migrated: deactivate it through its original uninstall script first, then activate the package. Edited or unmanaged blocks require review.

## Requirements and dependency consent

The installer supports Windows PowerShell 5.1 and PowerShell 7 on Windows; the qualified environment remains Windows x64 with PowerShell 7.7.1. Unix mode needs Microsoft Coreutils and the Windows .NET Framework C# compiler. Hardware providers remain optional and subject to permissions. No compiler or new runtime dependency is downloaded.

Coreutils discovery checks `ls.exe` product metadata from PATH and registered Coreutils installation locations, following the existing module's identification rules. A generic Git/Unix `ls.exe` does not qualify. When missing, the bootstrap explains:

```powershell
winget install --id Microsoft.Coreutils --exact --source winget
```

This identifier is documented by [Microsoft](https://learn.microsoft.com/en-us/windows/core-utils/overview). If WinGet is available, a separate explicit yes is required before it runs. Coreutils installation may elevate and may change its own shell integration. UnixPS does not accept dependency agreements silently, change PATH, or promise that the dependency installer is profile-neutral. Discovery is repeated afterward, including registry locations when the current process PATH is stale. Without WinGet, use the [Microsoft Coreutils releases](https://github.com/microsoft/coreutils/releases), then reopen PowerShell and retry. UnixPS itself remains a per-user install.

## Trust boundary and validation

Only the official `Haru3S/UnixPS` release API is queried, anonymously, using the documented `2026-03-10` API version. Default resolution uses `/releases/latest`; explicit stable versions use `/releases/tags/vMAJOR.MINOR.PATCH`. Drafts, prereleases, malformed versions and mismatched requested tags are refused. There is no main-snapshot fallback. Network failures, missing assets and API rate limits fail with retry guidance.

Expected assets are `UnixPS-<version>-runtime.zip`, `UnixPS-<version>-source.zip` and `SHA256SUMS.txt`. The bootstrap downloads only Runtime and checksums. Metadata must advertise the exact versioned GitHub download URLs and valid sizes. Redirects are followed explicitly, with HTTPS, a five-hop limit, no user-info and a small host allowlist: the intended repository's GitHub download path and GitHub's `release-assets.githubusercontent.com` or legacy `objects.githubusercontent.com` delivery hosts. Metadata remains on the intended API repository path. Destinations are checked before each request.

The checksum file has exactly two lowercase SHA-256 lines, two spaces before each archive filename, UTF-8 without BOM and LF endings. Archive bytes are verified before opening or extracting the ZIP. Checksums beside archives detect corruption and mismatched artifacts; they do not independently authenticate the publisher or replace signatures. No signing infrastructure or credential is embedded.

Before extraction, the bootstrap checks the complete ZIP namespace: one `UnixPS/` root, files only, no traversal, Windows path aliases/reserved names, backslashes, ADS, links, special entries or duplicate case-insensitive paths. There are limits of 512 entries, 64 MiB per file and 128 MiB expanded total; downloaded archives are limited to 100 MiB by advertised/actual size. Declared and streamed entry lengths must agree. All files must be represented exactly once in the runtime inventory, apart from `package.json` itself. Required lifecycle/module/legal/native source files must be present.

Every extracted file's SHA-256 is checked before any package script runs. Manifest and version.txt must match the selected release. The existing lifecycle manager then repeats its inventory and required-content validation before staging. The small bootstrap preflight is intentionally independent of downloaded code: executing a downloaded validator before verifying its inventory would cross the trust boundary too early. No lifecycle implementation is duplicated.

Downloads and extraction use one random temporary directory, removed on success and failure. Installation/profile/temp ancestors reject links. Process TLS 1.2 support is enabled temporarily for Windows PowerShell and restored afterward; no persistent terminal/network/policy setting is changed. Installer output is plain text and works with NO_COLOR or redirected output without requiring a theme engine.

## Upgrade and failure behavior

Repeating the installer selects the latest published stable release, preserves external configuration and reuses managed activation. The lifecycle manager's `-NoDowngrade` check runs under the installation lock, after re-reading state. A newer selected version cannot be silently replaced by an older release, even when concurrent installers overlap. Explicit Rollback remains available. Differing same-version files and edited activation shims are refused.

Invalid selection state is not guessed or overwritten. Recover from a valid saved pointer through the existing manager, then retry. An interrupted first install can leave configuration or an unselected verified version; identical-payload retry uses the existing recovery behavior. Profile activation is a separate operation: if it fails after installation, the bootstrap reports failure, explains that the runtime was installed, and does not print overall success. Review profile records, retry Activate or rerun with `-NoActivate`. No cross-file transaction is claimed.

Use the selected installed version's manager for maintenance:

```powershell
$root = Join-Path $env:LOCALAPPDATA UnixPS
$version = (Get-Content "$root\state.json" -Raw | ConvertFrom-Json).CurrentVersion
$manager = Join-Path $root "versions\$version\packaging\manage-package.ps1"
& $manager -Action Activate -Root $root
& $manager -Action Deactivate -Root $root
& $manager -Action Rollback -Root $root
& $manager -Action Recover -Root $root
& $manager -Action Uninstall -Root $root -WhatIf
& $manager -Action Uninstall -Root $root
```

Recover needs an independently located retained version's manager when state.json is unreadable. Run the actions individually as needed. Close sessions holding managed files before removal. Uninstall preserves root/config.psd1 and independently installed Coreutils. No background updater, scheduled task or service is installed.

## Release production

`.github/workflows/release.yml` runs only for pushed `v*` tags in the official repository. It uses `windows-2025` and **Windows PowerShell 5.1** for archive construction. The [runner image](https://github.com/actions/runner-images/blob/main/images/windows/Windows2025-Readme.md) is serviced; exact cross-image/.NET compression identity is not promised. `build/release.ps1` checks the tag against UnixPS.psd1 and version.txt before writing files, builds Source/Runtime, verifies every runtime inventory hash and emits `SHA256SUMS.txt`. Existing outputs are refused. Source contains bootstrap, build helpers, workflow and tests; Runtime omits bootstrap/build/CI/tests and retains complete required source and license material. Source and Runtime are published together to supply corresponding source.

Package/licensing/bootstrap fixtures run on both Windows PowerShell and the runner's PowerShell 7 before publication. The job requires only `contents: write` for release creation; source checkout does not persist credentials. GitHub CLI is a hosted development tool, never a UnixPS runtime dependency. The workflow checks existing releases including drafts, refuses replacement, uploads all three assets to a new draft and makes it public only after the upload succeeds. A failed upload can leave a draft for explicit review/removal and retry. No clobber/force option is used. A normal main push never publishes a release or creates a tag.

To publish the first installable release:

1. Review the bootstrap, local validation report and synchronized 1.2.0 metadata. Push the reviewed main commits so the raw bootstrap and release workflow exist. The separate Wiki workflow can then synchronize documentation normally.
2. Create and push the annotated `v1.2.0` tag at that reviewed commit. The workflow refuses a tag/manifest/version.txt mismatch. Do not move an existing tag to repair a release.
3. Inspect Release Packaging and verify the two ZIP assets plus SHA256SUMS.txt on the stable release. If an incomplete draft remains, review/remove it explicitly before rerunning the failed job; existing releases are never overwritten automatically.
4. Verify downloads, checksums, redirected GitHub asset delivery, installation and updating in disposable clean Windows environments on both hosts. Confirm current-host profile activation, no current-session claim, and no-op repeat behavior.
5. Only then describe remote installation as operational. Local fixtures and YAML checks do not establish hosted authentication, release visibility, actual delivery URLs, rate limits or clean-machine dependency installation behavior.

GitHub's [release API](https://docs.github.com/en/rest/releases/releases), [tag workflow triggers](https://docs.github.com/en/actions/how-tos/write-workflows/choose-when-workflows-run/trigger-a-workflow) and [CLI release creation](https://cli.github.com/manual/gh_release_create) define these operations. No publication occurs when running local tests/build scripts.
