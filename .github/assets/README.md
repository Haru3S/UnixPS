<!-- SPDX-License-Identifier: CC-BY-4.0 -->
# README assets

UnixPS uses Tabler's terminal icon as project artwork and a transgender pride color divider beneath the README subtitle.

| Asset | Source and modifications |
| --- | --- |
| [terminal-2.svg](terminal-2.svg) | Original [Tabler Icons terminal-2](https://github.com/tabler/tabler-icons/blob/169bd1f5f60ebfd2db9c9f74b8eb0f10fd860621/icons/outline/terminal-2.svg), unchanged. |
| [terminal-2-dark.svg](terminal-2-dark.svg) | The same icon with only `stroke="currentColor"` changed to `stroke="#cad3f5"` for visibility on dark backgrounds. Geometry is unchanged. |
| [TransFlag Colours.svg](TransFlag%20Colours.svg) | Copied unchanged from [phoxy-web](https://github.com/Haru3S/phoxy-web/blob/4f38e22803c109330360eaf1777b05aeb21ef116/.github/assets/TransFlag%20Colours.svg), revision `4f38e22803c109330360eaf1777b05aeb21ef116`. Displayed locally at 400 pixels wide. |

Terminal icon upstream: [Tabler Icons](https://github.com/tabler/tabler-icons), by **Paweł Kuna**. Revision: `169bd1f5f60ebfd2db9c9f74b8eb0f10fd860621`.

License: **MIT**. The complete [upstream license](https://github.com/tabler/tabler-icons/blob/169bd1f5f60ebfd2db9c9f74b8eb0f10fd860621/LICENSE) is retained in [LICENSE-tabler-icons.txt](LICENSE-tabler-icons.txt). This notice applies to these icon assets; UnixPS's own code/documentation grants are separate. See [licensing boundaries](../../licenses/README.md) and [third-party notices](../../licenses/THIRD-PARTY-NOTICES.md).

The README uses a `picture` element to select the dark-background variant when the reader prefers a dark color scheme, with the original icon as its light-background fallback. Both assets are local; no icon service is required.

The divider SVG contains no embedded licensing notice, and the upstream license API returned no repository license for its pinned revision. Its original terms are retained; no MIT, GPL, or CC-BY license is assigned to it here. See the [third-party notices](../../licenses/THIRD-PARTY-NOTICES.md).

The 1.0.0 review rechecked both the pinned and current repository license endpoints; both returned HTTP 404 while the pinned source tree remained accessible. This does not establish a license grant. No authorship or redistribution permission is inferred from that absence.

The [screenshot inventory](screenshots/README.md) documents two supplied terminal captures: the default sysinfo summary and lsusb/lspci inventory. The PNG bytes are unchanged, with verified commands, dimensions, fingerprints and privacy observations recorded separately from unknown capture metadata. Existing SVG bytes and upstream notices remain unchanged.
