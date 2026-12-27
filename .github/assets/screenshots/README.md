<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Terminal screenshots

The documentation uses two manually captured terminal images supplied for UnixPS 1.0.0. Both files were inspected before naming and integration. Their pixels, colors, typography and PNG bytes are unchanged; only filenames were changed. No additional screenshots are required for this documentation scope.

| File | Supplied filename | Visible command | Dimensions |
| --- | --- | --- | --- |
| [sysinfo-summary.png](sysinfo-summary.png) | sysinfo.png | sysinfo | 766 x 192 pixels |
| [device-tools.png](device-tools.png) | lsusb_lspci.png | lsusb; lspci | 885 x 608 pixels |

The first image shows the default CPU, GPU, RAM, motherboard and physical storage summary. The second shows USB device names/vendor-product IDs and PCI bus/device/function addresses with device descriptions. A screenshot represents the visible output, not a guarantee that every device or possible report field is pictured.

```powershell
sysinfo
lsusb; lspci
```

## Provenance and privacy

The images were supplied as manual terminal captures for UnixPS documentation. Capture date, capture tool, terminal application, host version, font, theme/settings and an individual photographer credit were not provided. File dimensions and content above were verified directly; file timestamps and familiar colors are not used to infer missing capture details.

Both captures contain the visible prompt label R3S. That label and the hardware model/device information remain as supplied. Review found no visible hostname, full personal filesystem path, hardware serial number, hardware UUID, product key or full PnP instance identifier. The displayed USB vendor/product IDs and PCI bus addresses are command data, not unique serials. No redaction, additional crop, optimization or reconstruction was applied. Future replacement captures should still be checked for personal prompt text, custom mount folders, identifying firmware strings and unrelated history.

No separate screenshot-specific license or photographer attribution was supplied. Preserve this provenance and any later verified attribution; do not infer authorship from the UnixPS software credit or assign a new license to captured third-party material. The [existing software/prose licensing boundaries](../../../licenses/README.md) and [third-party notices](../../../licenses/THIRD-PARTY-NOTICES.md) remain unchanged. In particular, the divider's unresolved upstream licensing notice is separate and remains in force.

## References and image handling

README uses repository-relative Markdown image paths. Wiki sources use canonical raw image URLs pointing to these same two files in the main repository, because the separate GitHub Wiki does not inherit the code repository's directory tree. Before publishing the Wiki, make the images available on main at .github/assets/screenshots/sysinfo-summary.png and device-tools.png. No second image copy or Wiki-relative ../assets path is needed. If the asset repository, branch or documentation host changes, retarget those Wiki URLs; local existence checks do not prove unpublished URLs are already live.

Source and runtime archives include the same PNG files and this inventory. The runtime integrity manifest records their hashes. For an offline documentation renderer or later Phoxel migration, replace the canonical raw URLs with paths to the included screenshot directory as appropriate for that renderer. Ordinary repository README paths need no publishing adjustment.

Keep natural image proportions, descriptive alternative text and a simple vertical presentation. If future handling is necessary, retain originals and record any minor crop or lossless optimization; do not add terminal frames, retype output, alter the displayed colors/fonts or substitute mockups.

## File fingerprints

| File | SHA-256 |
| --- | --- |
| sysinfo-summary.png | 833de98d684cdf3f1d7eab530b8016f13ae4653a1d6ddf680fd595e98b708bde |
| device-tools.png | 97a81bff393534c230b2d1febd3c541ccd0ceb7c0caa7b077cd7bc10f7387bd2 |
