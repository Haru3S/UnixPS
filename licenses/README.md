<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# Licensing boundaries

The owner licenses UnixPS's original software under **GNU General Public License version 3 or, at your option, any later version** (`GPL-3.0-or-later`). This is an explicit grant of the "or later" option, not a grant restricted to version 3. The complete official GNU GPL version 3 text is in [LICENSE.md](../LICENSE.md).

Original documentation prose is licensed under **Creative Commons Attribution 4.0 International** (`CC-BY-4.0`), with the complete official text in [CC-BY-4.0.md](CC-BY-4.0.md). All original code, including code examples within documentation, is **GPL-3.0-or-later**. **AGENTS.md is GPL-3.0-or-later in its entirety**, as an explicit exception to the documentation-prose grant. Attribute original UnixPS documentation to **Phoxy Fox**, retain the license link and supplied attribution, and indicate changes as required by that license. No additional copyright holder or copyright year is asserted here.

These licenses apply to different material; they are not an offer to choose either license for every file. Third-party material retains its own original terms and notices, as catalogued in [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md). Referenced legal texts and embedded third-party material are excluded from the original-documentation grant.

| Material | Scope | SPDX identifier |
| --- | --- | --- |
| All original code, tests, configuration, installation and packaging scripts, and code examples within documentation | Root `.ps1`/`.psm1`/`.psd1`, `commands/`, `private/`, `native/`, `tests/`, `build/`, `themes/catalog.psd1`, `themes/roles.psd1`, `themes/palettes/default.psd1`, original repository settings, version metadata, and original documentation code examples | `GPL-3.0-or-later` |
| Repository agent instructions | `AGENTS.md` in its entirety, including prose | `GPL-3.0-or-later` |
| Original prose, guides, and attribution/catalogue prose | Prose in `README.md`, original `.github/**/*.md`, `docs/**/*.md`, and `licenses/`; local reports/changelog when distributed. Excludes AGENTS.md, original code examples, and identified third-party material | `CC-BY-4.0` |
| Incorporated upstream palettes | `themes/palettes/catppuccin-mocha.psd1`, `dracula.psd1`, `nord.psd1`; upstream color definitions retain MIT, with integration provenance recorded in those files | `MIT` |
| Incorporated icon and its recolored variant | `.github/assets/terminal-2.svg`, `terminal-2-dark.svg` | `MIT` |
| Upstream license texts/copyright notices and other identified third-party excerpts | Root/legal documents' quoted official texts, `themes/licenses/*.txt`, `.github/assets/LICENSE-tabler-icons.txt`, and any identified excerpts | Their respective original terms; never relicensed by the enclosing document |

SPDX comments identify original source and documentation files. A document combining original prose and original code examples uses `CC-BY-4.0 AND GPL-3.0-or-later`: CC-BY-4.0 applies to the prose, GPL-3.0-or-later to the code, rather than applying both grants to each part. AGENTS.md uses only GPL-3.0-or-later. The catalogue above supplies the identifiers for unchanged upstream assets/data without inserting headers into upstream files. Original semantic bindings and launcher implementation are separate from the MIT palettes. Installed dependencies and services are not part of the UnixPS license grant.

## Official legal text sources

The two legal documents use Markdown headings, paragraphs, and clause labels, following the established layouts in [markdown-licenses](https://github.com/IQAndreas/markdown-licenses/blob/66202b51f3cfa74d8008e395f89d403a7f5a27ed/gnu-gpl-v3.0.md) and [Creative-Commons-Markdown](https://github.com/idleberg/Creative-Commons-Markdown/blob/eaba9eb3f69a4d257ba3159fc3991007a65a18bc/4.0/by.markdown). Their wording is checked against the official plain-text sources below, including complete notices and application instructions. Formatting examples had older URLs, capitalization changes, and an omitted CC0 notice, so the official source wording takes precedence. There are no code fences. Application examples inside the GPL are part of its official text, not assertions that their sample names or years describe UnixPS. The project grant above establishes GPL-3.0-or-later separately from the GPL version 3 text.

| Document | Official source | SHA-256 of original downloaded UTF-8 text (LF) |
| --- | --- | --- |
| `LICENSE.md` | [GNU GPL version 3](https://www.gnu.org/licenses/gpl-3.0.txt) | `3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986` |
| `CC-BY-4.0.md` | [Creative Commons legal code](https://creativecommons.org/licenses/by/4.0/legalcode.txt) | `9ba9550ad48438d0836ddab3da480b3b69ffa0aac7b7878b5a0039e7ab429411` |

## Distribution

Use the local source/runtime archive builder described in [developer licensing guidance](../docs/dev/licensing.md) and [distribution architecture](../docs/dev/distribution.md). Both archive kinds include both official licenses, this scope document, third-party notices and every applicable upstream notice, with native source/build logic; source archives additionally include development infrastructure. Preserve upstream copyright statements and document modifications. Shipping a binary requires compliance with the GPL's applicable Corresponding Source requirements; including a license file alone is insufficient. External dependency redistribution requires a fresh version-specific notice/license audit.

`LICENSE.md` is a conventional GitHub license filename. A detector may report GPL version 3 without distinguishing the separate "or later" grant, or omit the documentation license and nested notices. Read this scope document and SPDX declarations for the full structure. No remote repository or license scanner was used to claim a verified GitHub detection result.
