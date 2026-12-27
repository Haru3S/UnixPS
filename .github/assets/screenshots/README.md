<!-- SPDX-License-Identifier: CC-BY-4.0 AND GPL-3.0-or-later -->
# Genuine terminal captures

No screenshot images have been added yet. This directory reserves the curated, privacy-reviewed documentation captures below. Do not create images by rendering text transcripts, drawing fake terminal chrome, using generated mockups, or placing deterministic fixture output behind live-hardware captions.

| Proposed filename | Actual command and caption |
| --- | --- |
| general-usage.png | ls -lah; UnixPS\type -t ls — native file listing and UnixPS command discovery in PowerShell. |
| sysinfo-summary.png | sysinfo — live concise hardware summary, partitions hidden. |
| sysinfo-full.png | sysinfo --full --partitions — live extended hardware with verified partitions. |
| hardware-tools.png | free -h --verbose; lscpu; lsblk -f — reported Windows memory, CPU and storage. |
| device-tools.png | lsusb; lspci — present PnP inventory, not inferred physical topology. |
| watch.png | watch -n 1 --count 5 { Get-Date -Format T } — actual periodic terminal display. |
| themes/default.png | sysinfo; free -h — Default with the terminal's existing ANSI palette identified in the caption. |
| themes/catppuccin-mocha.png | sysinfo; free -h — upstream Catppuccin Mocha foreground roles. |
| themes/dracula.png | sysinfo; free -h — upstream Dracula foreground roles. |
| themes/nord.png | sysinfo; free -h — upstream Nord foreground roles. |

## Capture procedure

Open a disposable supported PowerShell child in a graphical terminal using -NoProfile. Import UnixPS from the existing checkout, then define a process-only prompt without personal paths if the normal Oh My Posh prompt reveals identity. The ordinary terminal appearance may be retained when privacy-safe; do not edit settings or profiles.

```powershell
Import-Module "$HOME\.unixps\UnixPS.psd1" -NoClobber -DisableNameChecking
function prompt { 'PS> ' }
Clear-Host
sysinfo
```

Use the actual prompt and command execution, not a printed imitation of a prompt. Keep a consistent terminal size, font and framing, for example 100 columns by 32 rows where the terminal permits a temporary resize. Capture only the terminal window with an existing screenshot facility. Do not change the live clipboard for this task: use a capture method that saves directly to a file, or obtain explicit permission first. Do not capture unrelated application windows/history.

For theme comparisons, change only the imported module in that disposable child; repeat the same commands and capture each theme:

```powershell
& (Get-Module UnixPS) { $script:Theme = (Read-UnixPSTheme 'Default').Styles }
sysinfo
free -h
```

Repeat with Catppuccin Mocha, Dracula and Nord, then close the child. This temporary internal style override is a capture technique, not a public configuration interface; normal users edit config.psd1 and reload. The Default caption must name or describe the actual terminal palette. No Windows Terminal/Oh My Posh setting is changed.

Review every image for usernames, hostnames, personal paths, custom mount folders, serials, hardware UUIDs, PnP instance suffixes and unrelated history. Prefer default PnP/storage text rather than raw JSON or verbose IDs. Omit or recapture sensitive content instead of fabricating replacement output. Record actual host/version, date, terminal/palette, commands, framing, capture method, any crop/redaction and provenance in this file when adding an image. Attribute supplied captures only when authorship is known; do not infer a photographer or silently assign third-party UI/artwork rights.

Use descriptive alt text and a caption beside each embedded image, with a copyable command example. Add only reviewed PNG, JPEG or WebP images; optimize dimensions/compression without changing depicted output. Source/runtime packaging includes those formats only under this curated directory because distributed Wiki pages may refer to them. Keep the curated set small rather than bundling raw capture sessions or editor artifacts. Existing icons and divider retain their separate upstream notices.
