<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# README assets

The README uses original artwork by **Phoxy Fox**: UnixPS wordmarks in the header
and a gradient Phoxel wordmark in the footer. Each picture selects a light- or
dark-background variant and retains a light-background fallback. Artwork is local;
the four solid Neon Dusk badges are served by Shields.io.

## Current identity artwork

The UnixPS and Phoxel logos are original, self-made artwork created by **Phoxy Fox**.
The header uses the UnixPS wordmark; the footer uses the Phoxel gradient wordmark.
The light- and dark-background variants preserve the original artwork without
redrawing, recoloring, or changing its SVG geometry. Fingerprints below use
UTF-8/LF, matching the repository's SVG checkout convention.

| Asset | Use | SHA-256 (UTF-8, LF) |
| --- | --- | --- |
| [unixps-on-dark.svg](unixps-on-dark.svg) | UnixPS lockup for dark backgrounds | `3c275ee7d33a4cb0974599047921628617587ec0d7f5a73bf8a8621ae94d338f` |
| [unixps-on-light.svg](unixps-on-light.svg) | UnixPS lockup for light backgrounds | `5fb055b65c66be2f82359a12af4c5aacffed1cbb5004af4cd793fade9c90985e` |
| [phoxel-logo-gradient-on-dark.svg](phoxel-logo-gradient-on-dark.svg) | Phoxel gradient footer for dark backgrounds | `950c21aa3004e02bf064036d012be5e9138e93fa1b85f377b0c043f1ddc258c6` |
| [phoxel-logo-gradient-on-light.svg](phoxel-logo-gradient-on-light.svg) | Phoxel gradient footer for light backgrounds | `ddba95b669a22c3ea7e4ad8182c1ec88fdf388adbec5dd52dfa33556e1952186` |

Artwork credit for the UnixPS and Phoxel logos belongs to **Phoxy Fox**.
The retained Tabler MIT notice applies only to its original terminal icons, not
to this original artwork. Software and documentation licensing boundaries remain
in [the project scope document](../../licenses/README.md).

The supplied transgender pride divider matches the existing file byte-for-byte
(SHA-256 `143c3d705adf5e3186d94bca2aed154eea99ec5938febd38945a195cf068bd32`).
Its existing provenance and licensing observations remain below. Both terminal
screenshots also retain their existing pixels, filenames, and attribution records.

## Retained asset provenance

| Asset | Source and modifications |
| --- | --- |
| [terminal-2.svg](terminal-2.svg) | Original [Tabler Icons terminal-2](https://github.com/tabler/tabler-icons/blob/169bd1f5f60ebfd2db9c9f74b8eb0f10fd860621/icons/outline/terminal-2.svg), unchanged. |
| [terminal-2-dark.svg](terminal-2-dark.svg) | The same icon with only `stroke="currentColor"` changed to `stroke="#cad3f5"` for visibility on dark backgrounds. Geometry is unchanged. |
| [TransFlag Colours.svg](TransFlag%20Colours.svg) | Copied unchanged from [phoxy-web](https://github.com/Haru3S/phoxy-web/blob/4f38e22803c109330360eaf1777b05aeb21ef116/.github/assets/TransFlag%20Colours.svg), revision `4f38e22803c109330360eaf1777b05aeb21ef116`. Displayed locally at 400 pixels wide. |

Terminal icon upstream: [Tabler Icons](https://github.com/tabler/tabler-icons), by **Paweł Kuna**. Revision: `169bd1f5f60ebfd2db9c9f74b8eb0f10fd860621`.

License: **MIT**. The complete [upstream license](https://github.com/tabler/tabler-icons/blob/169bd1f5f60ebfd2db9c9f74b8eb0f10fd860621/LICENSE) is retained in [LICENSE-tabler-icons.txt](LICENSE-tabler-icons.txt). This notice applies to these icon assets; UnixPS's own code/documentation grants are separate. See [licensing boundaries](../../licenses/README.md) and [third-party notices](../../licenses/THIRD-PARTY-NOTICES.md).

The two Tabler terminal icons are retained with their original attribution and MIT notice. They are no longer used as the README header.

The divider SVG contains no embedded licensing notice, and the upstream license API returned no repository license for its pinned revision. Its original terms are retained; no MIT, GPL, or CC-BY license is assigned to it here. See the [third-party notices](../../licenses/THIRD-PARTY-NOTICES.md).

The 1.0.0 review rechecked both the pinned and current repository license endpoints; both returned HTTP 404 while the pinned source tree remained accessible. This does not establish a license grant. No authorship or redistribution permission is inferred from that absence.

The [screenshot inventory](screenshots/README.md) documents two supplied terminal captures: the default sysinfo summary and lsusb/lspci inventory. The PNG bytes are unchanged, with verified commands, dimensions, fingerprints and privacy observations recorded separately from unknown capture metadata. The screenshot bytes, existing divider, legacy icon files, and upstream notices remain unchanged.
