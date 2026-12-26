<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Third-party notices

Original catalogue prose is CC-BY-4.0. Referenced third-party works, licenses, and copyright statements retain their own terms. Neither UnixPS's GPL-3.0-or-later software grant nor its documentation grant relicenses those works.

## Incorporated material

| Material and upstream attribution | Local scope | License and retained notice | Exact upstream source |
| --- | --- | --- | --- |
| Catppuccin Mocha, Catppuccin contributors | `themes/palettes/catppuccin-mocha.psd1`: all 26 named upstream colors | `MIT`; [full notice](../themes/licenses/catppuccin-mocha.txt), copyright (c) 2021 Catppuccin | [palette.json](https://github.com/catppuccin/palette/blob/07d02aa110ef9eb7e7427afca5c73ba9cf7f8ebd/palette.json), Mocha |
| Dracula, Zeno Rocha and Dracula Theme contributors | `themes/palettes/dracula.psd1`: 12 upstream palette entries | `MIT`; [full notice](../themes/licenses/dracula.txt), copyright (c) 2023 Dracula Theme | [README](https://github.com/dracula/dracula-theme/blob/f7dd2bb6a8a35637a398e8a8a3a0bab5174aa18d/README.md), Dracula table |
| Nord, Sven Greb / Arctic Ice Studio | `themes/palettes/nord.psd1`: all 16 numbered upstream colors | `MIT`; [full notice](../themes/licenses/nord.txt), copyright (c) 2016-present Sven Greb; retain upstream contact details | [nord.css](https://github.com/nordtheme/nord/blob/1cef71605416a222e57225b544540ce0fcec18d4/src/nord.css) |
| Tabler Icons terminal-2, Paweł Kuna | `.github/assets/terminal-2.svg` and `terminal-2-dark.svg` | `MIT`; [full notice](../.github/assets/LICENSE-tabler-icons.txt), copyright (c) 2020-2026 Paweł Kuna | [original SVG](https://github.com/tabler/tabler-icons/blob/169bd1f5f60ebfd2db9c9f74b8eb0f10fd860621/icons/outline/terminal-2.svg) |
| Transgender pride color divider from Haru3S/phoxy-web | `.github/assets/TransFlag Colours.svg`, unchanged | No embedded license notice; no repository license was returned by the upstream license API at this revision. No SPDX license identifier or replacement license is asserted. | [pinned SVG](https://github.com/Haru3S/phoxy-web/blob/4f38e22803c109330360eaf1777b05aeb21ef116/.github/assets/TransFlag%20Colours.svg) |

Palette colors/names are unchanged, transcribed into PowerShell data with source metadata; UnixPS selects semantic bindings separately. The original Tabler SVG is unchanged; the dark variant changes only its stroke from `currentColor` to `#cad3f5`. Icon geometry is unchanged. See [theme provenance](../docs/dev/themes.md) and [asset provenance](../.github/assets/README.md). All full upstream notices remain in their existing locations and must accompany packages containing these materials. The licensing of original integration logic remains GPL-3.0-or-later.

The imported phoxy-web divider is excluded from the Tabler MIT grant and the original UnixPS code/documentation grants. Its downstream licensing terms require clarification before making an additional redistribution grant; source provenance does not itself grant a license.

## Official license documents

The GPL text in [LICENSE.md](../LICENSE.md) retains the Free Software Foundation's copyright and verbatim-copy notice. The CC BY 4.0 text in [CC-BY-4.0.md](CC-BY-4.0.md) retains Creative Commons' complete legal code and notices, including its CC0 dedication of the license text. These legal documents are not relicensed as original UnixPS prose. Existing Markdown layouts were consulted for formatting only; complete official wording prevails. See [source records](README.md#official-legal-text-sources).

## Independently installed dependencies and services

No external executable, library, compiler, runtime, test framework, or package-manager binary is vendored in UnixPS source packages. The local generated native color launchers are UnixPS software, built from `native/coreutils-color.cs`; their presence in an ignored cache does not make external Coreutils part of UnixPS.

| Component | Use and licensing boundary |
| --- | --- |
| Microsoft Coreutils for Windows / uutils | Separately installed executables discovered and launched by path. Installed `ls` reports uutils 0.11.0; [upstream uutils license](https://github.com/uutils/coreutils/blob/0.11.0/LICENSE) and [Microsoft installer/packaging license](https://github.com/microsoft/coreutils/blob/main/LICENSE) are MIT. This is not GNU Coreutils. The distribution and its transitive components require their own version-specific audit before redistribution; the audited local installation had no discoverable LICENSE/NOTICE/COPYING files. UnixPS does not redistribute it or assert that these top-level MIT licenses cover every component of that distribution. |
| Windows PowerShell 5.1, Windows APIs, CIM/Storage/PnpDevice, .NET Framework and its C# compiler | Existing Windows components used through their APIs/tools. Governed by applicable Microsoft/Windows terms; not bundled or relicensed. Modern .NET's open-source license must not be assumed to license the installed Windows .NET Framework distribution. |
| PowerShell 7 and its runtime dependencies | Separately installed host. [PowerShell source license](https://github.com/PowerShell/PowerShell/blob/master/LICENSE.txt) is MIT; distribution includes separate third-party notices. Not bundled. |
| Oh My Posh | Optional independently installed prompt; UnixPS does not modify or distribute its configuration/assets. [Upstream COPYING](https://github.com/JanDeDobbeleer/oh-my-posh/blob/main/COPYING) is MIT. Fonts/themes/plugins, if separately installed by the user, retain their own terms. |
| Pester 3.4.0 | Existing development/test dependency, not bundled. [Version-specific license](https://github.com/pester/Pester/blob/3.4.0/LICENSE) is Apache-2.0; do not assume all Pester versions share these exact notices. |
| Git / WinGet | Independently installed development/distribution tools, not bundled or required by the local archive builder. Future WinGet integration must audit the exact redistributed payload and dependencies. |
| Shields.io | Remote README badge rendering service; no service code is incorporated in UnixPS. Static badge labels are not proof of automated license detection. |

## Audit result and outstanding checks

No incompatible license was identified in the incorporated MIT material for the selected GPL-3.0-or-later software distribution. Existing notices and provenance are retained. This is a repository/payload inventory, not a claim to have audited every transitive component of independently installed software. No unresolved attribution was found for the incorporated palette/icon material. The external Microsoft Coreutils distribution's full notice inventory remains unverified and blocks bundling that distribution without a new audit.

GitHub documents `LICENSE.md` as a supported root filename. Automatic detection may identify only GPL version 3, omit CC-BY-4.0 or nested MIT notices, or ignore the separate "or later" grant; Markdown-sensitive tools may require explicit license paths. No remote GitHub detection or local Licensee result has been verified. Explicit SPDX metadata, local license links, and the scope table are authoritative for the project's grant, rather than a single repository badge. See [developer guidance](../docs/dev/licensing.md) for package and WinGet requirements.
