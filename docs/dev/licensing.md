<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Licensing and packaging

The owner approved GPL-3.0-or-later for all original code (including documentation code examples) and all of AGENTS.md, CC-BY-4.0 for original documentation prose, and preservation of third-party terms. This work belongs to the 0.4.0 milestone. [Licensing boundaries](../../licenses/README.md) contains the explicit GPL version 3 **or any later version** grant and the scope table. Legal texts retain official wording; headings/clause labels use Markdown rather than code fences. No copyright holder or year is invented.

Original executable source/configuration and AGENTS.md use SPDX-License-Identifier: GPL-3.0-or-later comments. Prose-only original Markdown documentation uses CC-BY-4.0; documents containing original code examples use CC-BY-4.0 AND GPL-3.0-or-later, with the grants scoped to prose/code respectively. Root repository settings and version metadata follow the software grant. Upstream palette/icon files and full notices remain unchanged, with MIT identifiers supplied by the scope/third-party catalogue. Legal documents are exempt from added project-license headers; do not put CC-BY-4.0 on the GPL or an upstream notice.

The module manifest supplies PSData.LicenseUri pointing at the official GPL v3 page. Its custom PrivateData.Licensing fields explicitly identify GPL-3.0-or-later, CC-BY-4.0, and local scope/notices paths. A standard LicenseUri cannot express the whole mixed-material structure, and no unpublished repository URL is fabricated. Future publication should link to a stable project licensing page that retains the explicit or-later grant.

## Local distributable archive

```powershell
.\build\package.ps1 -WhatIf
.\build\package.ps1
.\build\package.ps1 -Kind Runtime
.\tests\licensing.ps1
```

The builder creates ignored `dist/UnixPS-<version>-source.zip` or `-runtime.zip`, with a `UnixPS/` root. Source includes development/test/build material; runtime excludes that infrastructure while retaining runtime sources, native helper source/build logic, guides/assets, both official licenses, scope, third-party notices and all MIT notices. It includes hidden .github assets explicitly, fixes ZIP timestamps/order for same-host reproducibility, and uses installed .NET ZIP APIs. Runtime inventory hashes verify file integrity but are not publisher signatures. Missing required notices/source, links, mismatched versions and overwrites are refused. See [payload/lifecycle design](distribution.md).

The allowlist excludes .git, local reports/changelog, installation state, test fixtures, generated native launchers, and externally installed dependencies. New source directories/extensions require an explicit package inventory update. Always inspect an archive's contents before distribution; the builder does not publish, install, or upload it. Include the corresponding source and build scripts when distributing original compiled launchers and satisfy the GPL's applicable source-conveyance requirements. A future binary-only installer needs a separate compliance review; an arbitrary upstream source link alone is not a substitute for required Corresponding Source.

## Third-party audit

[THIRD-PARTY-NOTICES.md](../../licenses/THIRD-PARTY-NOTICES.md) inventories the three MIT palettes and Tabler icon with pinned provenance, original copyright statements, local notices, and modifications. No incorporated MIT/GPL conflict or unresolved incorporated attribution was identified. Independently installed Coreutils/PowerShell/Windows/.NET Framework/Oh My Posh/Pester remain outside the payload; their complete distribution-level notices were not audited as redistributable dependencies. The local Coreutils install exposed no discoverable license/notice file, so bundling it requires further audit. Do not copy dependencies into bin or packages on the assumption that a top-level upstream MIT license covers their complete transitive payload.

## Future WinGet packaging

- Keep the primary software `License` field explicit as `GPL-3.0-or-later`; describe documentation as CC-BY-4.0 and third-party terms in release metadata/notes. `LicenseUrl` should resolve to a stable public project license/scope document once publication is authorized. The official GPL URL can explain the legal text but does not itself establish UnixPS's or-later grant.
- Include the same license/scope/notices files and applicable source/build materials in the actual installed payload. A WinGet manifest, README badge, EULA link, or dependency declaration does not replace bundled notices or GPL obligations.
- Prefer independently obtained dependencies over embedding Coreutils, PowerShell, runtimes, fonts, or prompt themes. If redistribution is planned, audit the exact versions, transitive licenses/notices, source obligations, and redistribution terms first.
- Use only approved real publisher/copyright metadata. Do not infer a legal company from a GitHub handle or future Phoxel branding. Indicate modifications and retain upstream copyrights.
- Validate payload contents, install/uninstall retention of licensing documents, manifest schema, architecture/version/source availability, URLs and hashes before any owner-authorized submission. See Microsoft's [WinGet manifest guidance](https://learn.microsoft.com/en-us/windows/package-manager/package/manifest).

No WinGet manifest, submission, remote repository, release, or publication is created by this change.

## License detection limitations

GitHub [supports LICENSE.md](https://docs.github.com/en/repositories/managing-your-repositorys-settings-and-features/customizing-your-repository/licensing-a-repository#determining-the-location-of-your-license), so the Markdown filename alone is not a known GitHub blocker. Detection engines vary: a whole-repository result can omit CC-BY-4.0, nested MIT material, or the distinction between GPL-3.0-only and GPL-3.0-or-later. Some tools expect LICENSE/COPYING or SPDX's LICENSES directory rather than these owner-selected paths. Point scanners at the explicit files and scope/SPDX metadata; do not add contradictory duplicate grants to satisfy a badge.

No Licensee installation or remote GitHub detector was available/used, so automatic recognition remains unverified. README badges use explicit labels and local links; they do not claim a detector result. The regression check verifies legal-content fingerprints after removing only the introduced Markdown formatting/whitespace and validates package inclusion against the working files. It does not provide legal advice or certify external distribution compliance.
